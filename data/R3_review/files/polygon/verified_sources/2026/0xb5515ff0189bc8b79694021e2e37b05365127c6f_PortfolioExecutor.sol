// SPDX-License-Identifier: UNLICENSED
// Flattened source downloaded from Etherscan
// Address: 0xb5515ff0189bc8b79694021e2e37b05365127c6f
// Contract Name: PortfolioExecutor



// ============================================================
// FILE: src/PortfolioExecutor.sol
// ============================================================
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.34;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";

import {IPortfolioExecutor} from "./interfaces/IPortfolioExecutor.sol";
import {IPortfolioExecutorFactory} from "./interfaces/IPortfolioExecutorFactory.sol";
import {UniswapCommandParser} from "./libraries/UniswapCommandParser.sol";

/// @dev Minimal Permit2 interface used by DEC-025 / DEC-037. Canonical Permit2
///      is the immutable singleton at `0x0000...22D473030F116dDEE9F6B43aC78BA3`
///      on every chain it's shipped to. We only need `approve` (to cap / raise
///      a spender's per-token allowance) and the `allowance` view (DEC-037 uses
///      it to read the current slot state before setting a new increment).
interface IPermit2Minimal {
    function approve(address token, address spender, uint160 amount, uint48 expiration) external;

    /// @notice Canonical Permit2 storage shape: `(amount, expiration, nonce)`.
    function allowance(address owner, address token, address spender)
        external view returns (uint160 amount, uint48 expiration, uint48 nonce);
}

/// @dev Minimal 1inch Aggregation Router / LOP v4 interface. Only exposes the
///      raw-invalidator read so `cancelOrder` can query how much of a specific
///      order hash is still unfilled at cancel time and decrement our Permit2
///      allowance by exactly that amount (DEC-037). Any signing contract added
///      to the factory whitelist MUST expose this read with the same semantics
///      (raw = 0 → never filled; raw = ~0 → fully filled; else → `~raw` is the
///      remaining-unfilled amount). See DEC-037 invariant I37.c.
interface IOneInchLOPMinimal {
    function rawRemainingInvalidatorForOrder(address maker, bytes32 orderHash)
        external view returns (uint256 remainingRaw);
}

/// @title PortfolioExecutor
/// @notice Per-user executor proxy that validates and executes DeFi operations.
///
/// ## Architecture
///
/// Deployed as an EIP-1167 minimal proxy via PortfolioExecutorFactory.
/// Each user has their own proxy instance. The implementation is shared.
///
/// ## Token flow
///
/// User's wallet --approve--> PortfolioExecutor (this contract)
/// PortfolioExecutor --transferFrom--> pull tokens from user's wallet
/// PortfolioExecutor --call--> DeFi protocol (swap, bridge, stake...)
/// DeFi protocol --returns tokens--> user's wallet (validated by calldata checks)
///
/// ## Per-token limits
///
/// Each (sessionKey, token) pair has independent limits: maxPerTx, maxDaily,
/// maxAllowance. This handles different decimals/values across tokens.
///
/// ## Central security invariant
///
///   Tokens can never leave to any address other than the user's wallet,
///   except to whitelisted protocol contracts where the user is the final beneficiary.
contract PortfolioExecutor is IPortfolioExecutor, ReentrancyGuard {
    using SafeERC20 for IERC20;

    // ──────────────────────────────────────────────────────────────────────────
    // Hardcoded selectors
    // ──────────────────────────────────────────────────────────────────────────

    // ERC-20
    bytes4 private constant SEL_ERC20_APPROVE       = bytes4(keccak256("approve(address,uint256)"));
    bytes4 private constant SEL_ERC20_TRANSFER      = bytes4(keccak256("transfer(address,uint256)"));
    bytes4 private constant SEL_ERC20_TRANSFER_FROM = bytes4(keccak256("transferFrom(address,address,uint256)"));

    // Permit2
    bytes4 private constant SEL_PERMIT2_APPROVE = bytes4(keccak256("approve(address,address,uint160,uint48)"));

    // Uniswap Universal Router
    bytes4 private constant SEL_UNISWAP_EXECUTE      = bytes4(keccak256("execute(bytes,bytes[],uint256)"));
    bytes4 private constant SEL_UNISWAP_EXECUTE_NO_DL = bytes4(keccak256("execute(bytes,bytes[])"));

    // LayerZero OFT
    bytes4 private constant SEL_LZ_SEND =
        bytes4(keccak256("send((uint32,bytes32,uint256,uint256,bytes,bytes,bytes),(uint256,uint256),address)"));

    // ──────────────────────────────────────────────────────────────────────────
    // DEC-025 / DEC-026 constants — pre-approved 1inch orders
    // ──────────────────────────────────────────────────────────────────────────

    /// @dev Canonical Permit2 singleton, deployed at the same address on every
    ///      chain that Permit2 ships to (Ethereum, Base, Polygon, Arbitrum,
    ///      Optimism, …). Hardcoded so the executor does not have to read it
    ///      from the factory on every `approveOrder` call. DEC-022 lists the
    ///      currently-targeted chains; zkSync Era has a different address and
    ///      is deliberately out of scope for v1.
    address internal constant PERMIT2 = 0x000000000022D473030F116dDEE9F6B43aC78BA3;

    /// @dev EIP-1271 magic value returned by `isValidSignature` on success.
    bytes4 internal constant EIP1271_MAGIC_VALUE = 0x1626ba7e;

    /// @dev EIP-1271 sentinel returned on any `isValidSignature` failure.
    ///      Canonical "invalid signature" value — not a revert, since some
    ///      LOP paths dislike reverts inside EIP-1271.
    bytes4 internal constant EIP1271_INVALID_VALUE = 0xffffffff;

    /// @dev EIP-712 domain typehash used to compute this executor's OWN
    ///      `_domainSeparator`, which is used to anchor the session-key signature
    ///      on `approveOrder` (DEC-026 fix for H-6). Distinct from the 1inch
    ///      domain stored on the factory's signing-contract entry — that one is
    ///      used for the Order hash that 1inch checks at fill time.
    bytes32 internal constant EIP712_DOMAIN_TYPEHASH =
        keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)");

    /// @dev Type hash for the session-key signature on `approveOrder`. Binds the
    ///      signature to (orderHash, deadline) so a captured signature cannot be
    ///      replayed against a different deadline or reused as a 1inch maker
    ///      signature on an EOA maker path. (DEC-026 fix for H-6 and M-2.)
    bytes32 internal constant APPROVE_ORDER_TYPEHASH =
        keccak256("ApproveOrder(bytes32 orderHash,uint48 deadline)");

    /// @dev `makerTraits` flag masks that the executor rejects / requires.
    ///      Layout per 1inch LOP v4: high bits carry the boolean flags.
    ///      We do NOT introspect nonce / expiration / series ranges — those are
    ///      1inch-internal bookkeeping enforced by 1inch itself at fill time.
    uint256 internal constant MAKER_TRAITS_HAS_EXTENSION_FLAG     = 1 << 249;
    uint256 internal constant MAKER_TRAITS_PRE_INTERACTION_FLAG   = 1 << 252;
    uint256 internal constant MAKER_TRAITS_POST_INTERACTION_FLAG  = 1 << 251;
    uint256 internal constant MAKER_TRAITS_USE_PERMIT2_FLAG       = 1 << 248;
    /// @dev DEC-037: require `ALLOW_MULTIPLE_FILLS` so every order uses LOP's
    ///      per-`orderHash` `_remainingInvalidator` (keyed by hash, always unique)
    ///      rather than the single-fill `_bitInvalidator` (keyed by
    ///      `nonceOrEpoch`, collides when the runner forgets to pick a unique
    ///      nonce per order). Removes a whole class of liveness bugs in the
    ///      multi-concurrent-order model.
    uint256 internal constant MAKER_TRAITS_ALLOW_MULTIPLE_FILLS_FLAG = 1 << 254;
    /// @dev DEC-037: reject `UNWRAP_WETH` on the maker side. Flag asks LOP to
    ///      route the Permit2 pull through the WETH contract and unwrap to
    ///      native before sending to the taker. Our executor only holds ERC-20
    ///      tokens (never native) and never receives from Permit2 as an
    ///      intermediary, so this flag can only misbehave here.
    uint256 internal constant MAKER_TRAITS_UNWRAP_WETH_FLAG       = 1 << 247;
    /// @dev DEC-037 post-audit fix: reject `NO_PARTIAL_FILLS`. Even with
    ///      `ALLOW_MULTIPLE_FILLS` set, LOP v4's `useBitInvalidator =
    ///      NO_PARTIAL_FILLS || !ALLOW_MULTIPLE_FILLS` — so the combination
    ///      would silently fall BACK to the `_bitInvalidator` (nonceOrEpoch
    ///      keyed) path that DEC-037 explicitly eliminates. Worse, our
    ///      `cancelOrder` reads `rawRemainingInvalidatorForOrder` (the
    ///      per-hash storage), which is untouched when LOP uses the bit
    ///      invalidator — our fallback fires even after partial fills, leading
    ///      to incorrect Permit2 decrements. Reject the flag at the gate to
    ///      guarantee every live order uses `_remainingInvalidator`.
    uint256 internal constant MAKER_TRAITS_NO_PARTIAL_FILLS_FLAG  = 1 << 255;

    /// @dev Capability bits enforced against `SessionConfig.allowedFunctions`.
    ///      The executor derives the expected bit from `(protocolType, selector)`
    ///      on every `execute` / `executeBatch` call and reverts `FunctionNotAllowed`
    ///      if the bit is not set. See `_requireFunctionBit` (the check),
    ///      `_erc20SelectorBit` (ERC-20 derivation), and the per-branch switch
    ///      inside `_validateCall`. `GENERIC_PARAM` reads `cfg.functionBit`
    ///      from the factory (DEC-030). `cancelOrder` intentionally does NOT
    ///      require a capability bit — it is gated by approver-or-owner auth
    ///      so a compromised-key owner can always unwind an approved order.
    uint256 internal constant BIT_SWAP     = 0; // Uniswap UR, approveOrder
    uint256 internal constant BIT_BRIDGE   = 1; // LayerZero OFT send, CCTP depositForBurn
    uint256 internal constant BIT_STAKE    = 2; // Aave supply/withdraw, Curve exchange, BRLA stake/unstake
    uint256 internal constant BIT_TRANSFER = 3; // ERC-20 transfer
    uint256 internal constant BIT_APPROVE  = 4; // ERC-20 approve, Permit2 approve

    // ──────────────────────────────────────────────────────────────────────────
    // Storage
    // ──────────────────────────────────────────────────────────────────────────

    address private _owner;
    /// @notice Factory reference — used for BOTH pause checks AND whitelist lookups.
    address private _factory;
    bool private _initialized;

    mapping(address => SessionConfig) private _sessionKeys;

    /// @notice Per-token spending limits: sessionKey => token => TokenLimit
    mapping(address => mapping(address => TokenLimit)) private _tokenLimits;

    /// @notice Tracks which tokens have limits set for a session key.
    ///         sessionKey => token[] (for enumeration on delete)
    mapping(address => address[]) private _sessionKeyTokens;

    /// @notice Source of truth for "this (key, token) has a configured limit".
    ///         Set/cleared alongside `_tokenLimits` writes so enumeration and
    ///         presence can diverge only through explicit user action.
    mapping(address => mapping(address => bool)) private _hasLimit;

    /// @notice DEC-025 / DEC-026 — pre-approved 1inch orders. Maps
    ///         `orderHash → ApprovedOrderInfo`. Zero `approver` means "not
    ///         approved". A non-zero entry means the order is live and
    ///         `isValidSignature` may return the EIP-1271 magic value (subject
    ///         to the additional gates on the approver session key).
    ///
    ///         DEC-026: storing `(makerAsset, verifyingContract)` alongside the
    ///         approver removes the previous H-4 issue where `cancelOrder`
    ///         accepted caller-supplied token / spender addresses and could be
    ///         steered to clear an unrelated Permit2 slot. Cancellation now
    ///         always targets the exact pair that was approved.
    ///
    ///         DEC-037: extended with `makingAmount`. `cancelOrder` reads the
    ///         live `rawRemainingInvalidatorForOrder` from the signing contract
    ///         to know how much of this hash is still unfilled, and decrements
    ///         the Permit2 allowance by exactly that amount. When the LOP
    ///         storage slot is still zero (order never touched by a taker), the
    ///         stored `makingAmount` is the fallback unfilled value.
    struct ApprovedOrderInfo {
        address approver;
        address makerAsset;
        address verifyingContract;
        uint256 makingAmount;
    }
    mapping(bytes32 => ApprovedOrderInfo) private _orderApprover;

    /// @dev Storage slot left intentionally empty. DEC-026's `_hasLiveOrder`
    ///      mapping was removed in DEC-037 (Wave 7e) now that multiple live
    ///      orders on the same `(makerAsset, verifyingContract)` slot are
    ///      explicitly supported. Kept as a named gap so the storage layout
    ///      doesn't renumber subsequent slots — cheap insurance for any future
    ///      upgrade that wants to reintroduce per-slot tracking.
    // solhint-disable-next-line var-name-mixedcase
    bytes32 private __gap_hasLiveOrder_DEC037;

    /// @notice DEC-026 — this executor's own EIP-712 domain separator. Used to
    ///         anchor the session-key signature on `approveOrder`. Computed once
    ///         at `initialize` time from `(name, version, chainId, address(this))`.
    ///         Distinct from the 1inch / signing-contract domain separator that
    ///         the factory stores for Order-hash recomputation.
    bytes32 private _domainSeparator;

    // ──────────────────────────────────────────────────────────────────────────
    // Internal errors (interface errors are inherited)
    // ──────────────────────────────────────────────────────────────────────────

    error ProtocolNotAllowed(address target);
    error SelectorNotAllowed(bytes4 selector, address target);
    error RecipientNotAllowed(address recipient, address wallet);
    error SpenderNotAllowed(address spender);
    error DirtyRecipientBits(bytes32 recipient);
    error NativeTransferNotAllowed(address target);
    error CalldataTooShort();
    error InvalidSendParamPointer(uint256 actual);
    error FactoryPaused();
    error SessionKeyStillActive(address key);
    error LengthMismatch();
    error NativeTransferFailed();
    error CalldataTooShortFor(string context);

    /// @notice Wave 7a: `msg.value` must exactly equal `value` on `execute`
    ///         and `sum(values[i])` on `executeBatch`. Without this, a
    ///         session-key runner could run multiple `value > 0` legs in a
    ///         single batch while attaching only one legs' worth of native
    ///         to the outer tx — the extra legs would silently draw from the
    ///         executor's sitting ETH balance (LZ refunds, prior dust,
    ///         attacker-to-wallet direct sends via `receive()`). DEC-035 made
    ///         `value > 0` on Uniswap actually consumable, so this accounting
    ///         gap turned from latent to exploitable via runner-MEV.
    error MsgValueMismatch(uint256 expected, uint256 received);

    // ──────────────────────────────────────────────────────────────────────────
    // Modifiers
    // ──────────────────────────────────────────────────────────────────────────

    modifier whenFactoryNotPaused() {
        _checkFactoryNotPaused();
        _;
    }

    modifier onlyOwner() {
        _checkOwner();
        _;
    }

    function _checkFactoryNotPaused() internal view {
        if (Pausable(_factory).paused()) revert FactoryPaused();
    }

    function _checkOwner() internal view {
        if (msg.sender != _owner) revert NotOwner();
    }

    /// @dev State-only pre-check: registered, not revoked, not expired, PERSISTENT cooldown.
    ///      Does NOT touch `allowedFunctions` or `usedFunctions` — per-bit checks happen
    ///      in `_requireFunctionBit` (DEC-030 + DEC-038).
    function _validateSessionKeyState() internal view {
        SessionConfig storage config = _sessionKeys[msg.sender];

        if (config.expiresAt == 0) revert SessionKeyNotRegistered(msg.sender);
        if (config.revoked) revert SessionKeyRevoked_(msg.sender);
        if (block.timestamp > config.expiresAt) revert SessionKeyExpired(msg.sender);

        // PERSISTENT: check cooldown. Skip when `lastExecution == 0` so a freshly
        // registered key is always allowed to fire its first call, regardless of
        // the absolute value of `block.timestamp` (small in Foundry default env).
        if (
            config.keyType == KeyType.PERSISTENT &&
            config.cooldown > 0 &&
            config.lastExecution != 0
        ) {
            uint256 nextAllowed = config.lastExecution + config.cooldown;
            if (block.timestamp < nextAllowed) revert CooldownNotElapsed(msg.sender, nextAllowed);
        }
    }

    /// @dev Enforce that `bit` is (a) allowed on the calling session key, and
    ///      (b) not already consumed (for ONE_TIME keys per DEC-038).
    function _requireFunctionBit(uint256 bit) internal view {
        SessionConfig storage config = _sessionKeys[msg.sender];
        if ((config.allowedFunctions & (1 << bit)) == 0) {
            revert FunctionNotAllowed(msg.sender, bit);
        }
        // DEC-038: per-bit burn check for ONE_TIME keys.
        if (config.keyType == KeyType.ONE_TIME &&
            (config.usedFunctions & (1 << bit)) != 0) {
            revert SessionKeyAlreadyUsed(msg.sender, bit);
        }
    }

    /// @dev DEC-038: post-execution book-keeping.
    ///      - ONE_TIME: OR `consumedMask` into `usedFunctions`, emit `SessionKeyUsed`.
    ///      - PERSISTENT: stamp `lastExecution` for cooldown enforcement.
    ///
    ///      No auto-revoke on full burn. Pre-implementation review identified
    ///      that auto-revoke regresses DEC-027 (single-bit ONE_TIME keys used
    ///      for approveOrder would have their approved order become unfillable
    ///      via `isValidSignature`). Defense-in-depth is preserved by
    ///      `_requireFunctionBit` (hard wall on further execution) and
    ///      `isSessionKeyValid` (fully-burnt semantic for off-chain readers).
    ///
    ///      Invariant: `_validateCall` guarantees `consumedMask & ~allowedFunctions == 0`
    ///      on every call, so no bits outside the key's allowed set ever reach this function.
    function _updateSessionKeyPost(uint256 consumedMask) internal {
        SessionConfig storage config = _sessionKeys[msg.sender];
        if (config.keyType == KeyType.ONE_TIME) {
            if (consumedMask != 0) {
                config.usedFunctions |= consumedMask;
                emit SessionKeyUsed(msg.sender, consumedMask);
            }
        } else {
            config.lastExecution = block.timestamp;
        }
    }

    // ──────────────────────────────────────────────────────────────────────────
    // Constructor — implementation base only
    //
    // H4: locks the implementation contract itself so no one can call initialize()
    // on it directly. Clones created via EIP-1167 have their own storage, so their
    // `_initialized` starts as false and the factory can initialize them normally.
    // ──────────────────────────────────────────────────────────────────────────

    constructor() {
        _initialized = true;
    }

    // ──────────────────────────────────────────────────────────────────────────
    // Initialization
    // ──────────────────────────────────────────────────────────────────────────

    function initialize(address owner_, address factory_) external override {
        if (_initialized) revert AlreadyInitialized();
        if (owner_ == address(0)) revert ZeroAddress();
        if (factory_ == address(0)) revert ZeroAddress();

        _owner = owner_;
        _factory = factory_;
        _initialized = true;

        // DEC-026: compute and pin this executor's EIP-712 domain separator.
        // Bound to `block.chainid` + `address(this)` so a session-key signature
        // captured from one executor cannot replay against another, and so an
        // approval signed on Base cannot replay on Polygon (each proxy has its
        // own per-chain address per DEC-022).
        _domainSeparator = keccak256(abi.encode(
            EIP712_DOMAIN_TYPEHASH,
            keccak256(bytes("PortfolioExecutor")),
            keccak256(bytes("1")),
            block.chainid,
            address(this)
        ));
    }

    // ──────────────────────────────────────────────────────────────────────────
    // Session key management — onlyOwner
    // ──────────────────────────────────────────────────────────────────────────

    function addSessionKey(address key, SessionParams calldata params) external override onlyOwner {
        _validateAddSessionKeyArgs(key, params);
        _writeSessionConfig(key, params);

        emit SessionKeyAdded(key, params.keyType, params.expiresAt);
    }

    /// @notice Register a new session key with initial token limits in a single tx.
    ///         Saves gas vs calling addSessionKey + N × setTokenLimit separately.
    function addSessionKeyWithLimits(
        address key,
        SessionParams calldata params,
        TokenLimitEntry[] calldata tokenLimits
    ) external override onlyOwner {
        _validateAddSessionKeyArgs(key, params);
        _writeSessionConfig(key, params);

        uint256 n = tokenLimits.length;
        for (uint256 i = 0; i < n; ) {
            address token = tokenLimits[i].token;
            if (token == address(0)) revert ZeroAddress();
            if (_hasLimit[key][token]) revert DuplicateTokenInEntries(token);

            _tokenLimits[key][token] = TokenLimit({
                maxPerTx: tokenLimits[i].limits.maxPerTx,
                maxDaily: tokenLimits[i].limits.maxDaily,
                dailySpent: 0,
                lastResetDay: block.timestamp / 86400,
                maxAllowance: tokenLimits[i].limits.maxAllowance,
                totalSpent: 0
            });

            _sessionKeyTokens[key].push(token);
            _hasLimit[key][token] = true;

            emit TokenLimitSet(
                key,
                token,
                tokenLimits[i].limits.maxPerTx,
                tokenLimits[i].limits.maxDaily,
                tokenLimits[i].limits.maxAllowance
            );
            unchecked { ++i; }
        }

        emit SessionKeyAdded(key, params.keyType, params.expiresAt);
    }

    /// @dev Shared argument validation for `addSessionKey*`. Rejects: zero key
    ///      address (H-3), `expiresAt == 0` (collides with the "unregistered"
    ///      sentinel — would register a key that's immediately rejected as
    ///      unregistered), overwriting an existing key (H-2 — a compromised
    ///      owner could otherwise re-provision a revoked/burnt ONE_TIME key).
    function _validateAddSessionKeyArgs(address key, SessionParams calldata params) private view {
        if (key == address(0)) revert ZeroAddress();
        if (params.expiresAt == 0) revert InvalidExpiresAt();
        if (_sessionKeys[key].expiresAt != 0) revert SessionKeyAlreadyRegistered(key);
    }

    /// @dev Writes the SessionConfig. Extracted so addSessionKey and
    ///      addSessionKeyWithLimits stay in sync when SessionConfig fields change.
    function _writeSessionConfig(address key, SessionParams calldata params) private {
        _sessionKeys[key] = SessionConfig({
            keyType: params.keyType,
            allowedFunctions: params.allowedFunctions,
            cooldown: params.cooldown,
            lastExecution: 0,
            expiresAt: params.expiresAt,
            allowedTransferRecipient: params.allowedTransferRecipient,
            _reservedUnused: 0,
            revoked: false,
            usedFunctions: 0
        });
    }

    function revokeSessionKey(address key) external override onlyOwner {
        if (_sessionKeys[key].expiresAt == 0) revert SessionKeyNotRegistered(key);
        _sessionKeys[key].revoked = true;
        emit SessionKeyRevoked(key);
    }

    function deleteSessionKey(address key) external override onlyOwner {
        SessionConfig storage config = _sessionKeys[key];
        if (config.expiresAt == 0) revert SessionKeyNotRegistered(key);
        // Can only delete if revoked or expired
        if (!config.revoked && block.timestamp <= config.expiresAt) revert SessionKeyStillActive(key);

        // Clean up token limits and the presence mapping
        address[] storage tokens = _sessionKeyTokens[key];
        uint256 tokenCount = tokens.length;
        for (uint256 i = 0; i < tokenCount; ) {
            address token = tokens[i];
            delete _tokenLimits[key][token];
            delete _hasLimit[key][token];
            unchecked { ++i; }
        }
        delete _sessionKeyTokens[key];

        delete _sessionKeys[key];
        emit SessionKeyDeleted(key);
    }

    // ──────────────────────────────────────────────────────────────────────────
    // Token limit management — onlyOwner
    // ──────────────────────────────────────────────────────────────────────────

    function setTokenLimit(address key, address token, TokenLimitParams calldata limits) external override onlyOwner {
        if (_sessionKeys[key].expiresAt == 0) revert SessionKeyNotRegistered(key);
        if (token == address(0)) revert ZeroAddress();

        TokenLimit storage existing = _tokenLimits[key][token];
        bool present = _hasLimit[key][token];

        _tokenLimits[key][token] = TokenLimit({
            maxPerTx: limits.maxPerTx,
            maxDaily: limits.maxDaily,
            dailySpent: present ? existing.dailySpent : 0,
            lastResetDay: present ? existing.lastResetDay : block.timestamp / 86400,
            maxAllowance: limits.maxAllowance,
            totalSpent: present ? existing.totalSpent : 0
        });

        if (!present) {
            _sessionKeyTokens[key].push(token);
            _hasLimit[key][token] = true;
        }

        emit TokenLimitSet(key, token, limits.maxPerTx, limits.maxDaily, limits.maxAllowance);
    }

    function removeTokenLimit(address key, address token) external override onlyOwner {
        if (_sessionKeys[key].expiresAt == 0) revert SessionKeyNotRegistered(key);
        if (!_hasLimit[key][token]) revert TokenLimitNotConfigured(key, token);

        delete _tokenLimits[key][token];
        delete _hasLimit[key][token];

        // Remove from _sessionKeyTokens array (swap-and-pop).
        address[] storage tokens = _sessionKeyTokens[key];
        uint256 n = tokens.length;
        for (uint256 i = 0; i < n; ) {
            if (tokens[i] == token) {
                tokens[i] = tokens[n - 1];
                tokens.pop();
                break;
            }
            unchecked { ++i; }
        }

        emit TokenLimitRemoved(key, token);
    }

    function getTokenLimit(address key, address token) external view override returns (TokenLimit memory) {
        return _tokenLimits[key][token];
    }

    // ──────────────────────────────────────────────────────────────────────────
    // Execution - session-key gated (inline per DEC-038)
    // ──────────────────────────────────────────────────────────────────────────

    function execute(
        address target,
        uint256 value,
        bytes calldata data,
        address spendToken,
        uint256 spendAmount
    )
        external payable override
        whenFactoryNotPaused
        nonReentrant
    {
        _validateSessionKeyState();

        // Wave 7a: `msg.value` must exactly equal `value`. Sitting native on
        // the executor (LZ refunds, dust) can only leave via `rescueNative`
        // (owner-only, pause-gated). See `MsgValueMismatch` NatSpec.
        if (msg.value != value) revert MsgValueMismatch(value, msg.value);

        // DEC-027 (M-new-1): validate calldata BEFORE any token movement. If we
        // pulled-and-approved first, a malicious ERC-20 with a `transferFrom`
        // callback could fire while the executor's allowance to `target` is
        // already live — and the callback could call `target` directly to drain
        // that allowance, bypassing validation entirely. Validate first so the
        // hook window never exists.
        IPortfolioExecutorFactory factoryRef = IPortfolioExecutorFactory(_factory);
        uint256 consumedMask = _validateCall(factoryRef, target, value, data, spendToken, spendAmount);

        bool approved = _pullAndApprove(spendToken, spendAmount, target);

        (bool success, bytes memory returnData) = target.call{value: value}(data);
        if (!success) revert ExecutionFailed(target, returnData);
        emit ExecutionPerformed(msg.sender, target, bytes4(data[:4]), value);

        // H1: reset approval to 0 to prevent leftover allowance if the target
        // didn't consume the full amount (slippage, partial fill, fee residue).
        if (approved) {
            IERC20(spendToken).forceApprove(target, 0);
        }

        _updateSessionKeyPost(consumedMask);
    }

    function executeBatch(
        address[] calldata targets,
        uint256[] calldata values,
        bytes[] calldata datas,
        address[] calldata spendTokens,
        uint256[] calldata spendAmounts
    )
        external payable override
        whenFactoryNotPaused
        nonReentrant
    {
        _validateSessionKeyState();

        uint256 n = targets.length;
        if (
            values.length != n ||
            datas.length != n ||
            spendTokens.length != n ||
            spendAmounts.length != n
        ) revert LengthMismatch();

        // Wave 7a: `msg.value` must exactly equal the sum of per-leg `values`.
        // Without this, a compromised session-key runner could bundle multiple
        // `value > 0` legs (notably the DEC-035 native-in shape) and draw the
        // shortfall from the executor's sitting ETH balance. See
        // `MsgValueMismatch` NatSpec for the full drain scenario.
        uint256 valueSum;
        for (uint256 i = 0; i < n; ) {
            valueSum += values[i];
            unchecked { ++i; }
        }
        if (msg.value != valueSum) revert MsgValueMismatch(valueSum, msg.value);

        IPortfolioExecutorFactory factoryRef = IPortfolioExecutorFactory(_factory);

        // DEC-038: accumulate the set-union of bits consumed across all legs; mark
        // them all used in a single post-update at the end of the batch. Within a
        // single batch, multiple calls on the same bit pass `_requireFunctionBit`
        // because the check is against storage (`usedFunctions`), not the
        // accumulator - consistent with the "batch is a composite execution" model.
        uint256 consumedMask;

        for (uint256 i = 0; i < n; ) {
            // DEC-027: validate first (see `execute` comment for rationale).
            consumedMask |= _validateCall(factoryRef, targets[i], values[i], datas[i], spendTokens[i], spendAmounts[i]);

            bool approved = _pullAndApprove(spendTokens[i], spendAmounts[i], targets[i]);

            (bool success, bytes memory returnData) = targets[i].call{value: values[i]}(datas[i]);
            if (!success) revert ExecutionFailed(targets[i], returnData);
            emit ExecutionPerformed(msg.sender, targets[i], bytes4(datas[i][:4]), values[i]);

            // H1: reset approval to 0 per-call to prevent leftover allowance carrying
            // into subsequent calls in the batch or beyond the tx.
            if (approved) {
                IERC20(spendTokens[i]).forceApprove(targets[i], 0);
            }
            unchecked { ++i; }
        }

        _updateSessionKeyPost(consumedMask);
    }

    // ──────────────────────────────────────────────────────────────────────────
    // Internal — pull + approve helper (shared by execute and executeBatch)
    // ──────────────────────────────────────────────────────────────────────────

    /// @dev Enforce limits, pull tokens from owner, approve `target`.
    ///      Returns true if an approval was granted (caller is expected to reset it).
    ///
    ///      Note: `target` is the direct callee of the upcoming .call(). If the
    ///      protocol uses a separate spender (e.g. Uniswap Universal Router pulls
    ///      via Permit2, not itself), the runner must set `spendToken = address(0)`
    ///      here and have already approved that spender via a prior call through
    ///      the executor's PERMIT2 path.
    function _pullAndApprove(address spendToken, uint256 spendAmount, address target)
        private returns (bool approved)
    {
        if (spendToken == address(0) || spendAmount == 0) return false;
        _enforceTokenLimits(msg.sender, spendToken, spendAmount);
        IERC20(spendToken).safeTransferFrom(_owner, address(this), spendAmount);
        IERC20(spendToken).forceApprove(target, spendAmount);
        return true;
    }

    // ──────────────────────────────────────────────────────────────────────────
    // Internal — token limits
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice Enforce per-token spending limits for a session key.
    ///         Checks maxPerTx, maxDaily, and maxAllowance. Updates running totals.
    function _enforceTokenLimits(address sessionKey, address token, uint256 amount) private {
        // Presence is the source of truth (not "all fields zero") so that
        // an explicitly set all-zero limit is still rejected as misconfigured.
        if (!_hasLimit[sessionKey][token]) {
            revert TokenNotAllowedForKey(sessionKey, token);
        }

        TokenLimit storage limit = _tokenLimits[sessionKey][token];

        // Per-tx limit
        if (limit.maxPerTx > 0 && amount > limit.maxPerTx) {
            revert PerTxLimitExceeded(token, amount, limit.maxPerTx);
        }

        // Daily limit
        if (limit.maxDaily > 0) {
            uint256 today = block.timestamp / 86400;
            if (today > limit.lastResetDay) {
                limit.dailySpent = 0;
                limit.lastResetDay = today;
            }
            uint256 newDailySpent = limit.dailySpent + amount;
            if (newDailySpent > limit.maxDaily) {
                revert DailyLimitExceeded(token, newDailySpent, limit.maxDaily);
            }
            limit.dailySpent = newDailySpent;
        }

        // Lifetime allowance
        if (limit.maxAllowance > 0) {
            uint256 newTotalSpent = limit.totalSpent + amount;
            if (newTotalSpent > limit.maxAllowance) {
                revert AllowanceLimitExceeded(token, newTotalSpent, limit.maxAllowance);
            }
            limit.totalSpent = newTotalSpent;
        }
    }

    // ──────────────────────────────────────────────────────────────────────────
    // Internal — validate + execute
    // ──────────────────────────────────────────────────────────────────────────

    // DEC-027: `_validateAndExecute` was removed — its body was inlined into
    // `execute` and `executeBatch` so the order is validate → pull → call,
    // closing the pre-Wave-5 hook window where a malicious token could drain
    // during the pull step.

    function _validateCall(
        IPortfolioExecutorFactory factoryRef,
        address target,
        uint256 value,
        bytes calldata data,
        address spendToken,
        uint256 spendAmount
    ) private returns (uint256 consumedBit) {
        (bool registered, IPortfolioExecutorFactory.ProtocolType pt) = factoryRef.getProtocol(target);

        // ETH: only LayerZero and Uniswap may receive native ETH
        if (value > 0) {
            if (
                !registered ||
                (pt != IPortfolioExecutorFactory.ProtocolType.LAYERZERO_OFT &&
                 pt != IPortfolioExecutorFactory.ProtocolType.UNISWAP_ROUTER)
            ) {
                revert NativeTransferNotAllowed(target);
            }
        }

        if (data.length < 4) revert CalldataTooShortFor("selector");
        bytes4 sel = bytes4(data[:4]);

        // DEC-030: derive the required capability bit from (protocolType, selector)
        // and enforce it BEFORE dispatching to the per-protocol validator. The
        // runner does not pass `functionBit` — single source of truth is the
        // `(pt, sel)` mapping below plus the per-selector `functionBit` field on
        // `GENERIC_PARAM` entries, set at factory construction.

        // If not registered, check openErc20Mode. Bit derivation piggybacks on
        // the ERC-20 selector shape; any other selector reverts inside
        // `_validateErc20` (SelectorNotAllowed) before state is touched.
        if (!registered) {
            if (!factoryRef.openErc20Mode()) revert ProtocolNotAllowed(target);
            uint256 bit = _erc20SelectorBit(sel, target);
            _requireFunctionBit(bit);
            _validateErc20(factoryRef, data, target, spendToken, spendAmount);
            return 1 << bit;
        }

        if (pt == IPortfolioExecutorFactory.ProtocolType.ERC20_TOKEN) {
            uint256 bit = _erc20SelectorBit(sel, target);
            _requireFunctionBit(bit);
            _validateErc20(factoryRef, data, target, spendToken, spendAmount);
            return 1 << bit;
        } else if (pt == IPortfolioExecutorFactory.ProtocolType.PERMIT2) {
            _requireFunctionBit(BIT_APPROVE);
            _validatePermit2(factoryRef, data, target);
            return 1 << BIT_APPROVE;
        } else if (pt == IPortfolioExecutorFactory.ProtocolType.UNISWAP_ROUTER) {
            _requireFunctionBit(BIT_SWAP);
            // Pre-fetch wrappedNative once; used by the parser for DEC-033
            // output-pin / DEC-035 input-pin, and then by the native-value
            // limit check below. Saves a second STATICCALL per native-in
            // call.
            address wn = factoryRef.wrappedNative();
            _validateUniswap(data, _owner, target, value, spendToken, spendAmount, wn);

            // Wave 7c: DEC-035 parser requires `spendToken == address(0)` so
            // `_pullAndApprove` early-returns without running
            // `_enforceTokenLimits`. That leaves native-in swaps outside the
            // session-key budget system — a swap-capable key that can submit
            // `msg.value` from the smart wallet could otherwise drain the
            // user's entire native balance to an arbitrary ERC-20 output
            // (parser gates recipient + slippage but not amount).
            //
            // Fix: charge `value` against the key's TokenLimit for the
            // corresponding `wrappedNative` ERC-20 (1 ETH == 1 WETH in base
            // units). The key must carry a WETH/WPOL limit to do native-in
            // swaps at all, and that limit now budgets both native and
            // ERC-20-wrapped swaps of the same asset (shared pool — accepted
            // as semantically correct for v1).
            if (value > 0) {
                _enforceTokenLimits(msg.sender, wn, value);
            }
            return 1 << BIT_SWAP;
        } else if (pt == IPortfolioExecutorFactory.ProtocolType.LAYERZERO_OFT) {
            _requireFunctionBit(BIT_BRIDGE);
            _validateLZ(data, _owner, target);
            return 1 << BIT_BRIDGE;
        } else if (pt == IPortfolioExecutorFactory.ProtocolType.GENERIC_PARAM) {
            // GENERIC_PARAM is ambiguous per-target (CCTP = bridge, Aave/Curve/BRLA
            // = stake, and future additions are runner-chosen). The expected bit
            // lives on the `SelectorConfig` populated at factory construction;
            // we pull the cfg once here and reuse it inside `_validateGenericWithConfig`.
            IPortfolioExecutorFactory.SelectorConfig memory cfg = factoryRef.getSelector(target, sel);
            if (!cfg.enabled) revert SelectorNotAllowed(sel, target);
            _requireFunctionBit(uint256(cfg.functionBit));
            _validateGenericWithConfig(cfg, data, _owner);
            return 1 << uint256(cfg.functionBit);
        }
        // DEC-038: terminal revert — every branch above returns `1 << bit`. If a
        // future `ProtocolType` variant is added and missed in the if-chain, an
        // implicit fallthrough would return 0 (= "no bit consumed") and silently
        // let the call pass with zero bit accounting. Revert instead — future-proof.
        revert ProtocolNotAllowed(target);
    }

    /// @dev Map an ERC-20 selector to its capability bit per DEC-030. Only
    ///      `approve` and `transfer` are accepted — every other selector is
    ///      rejected downstream by `_validateErc20` — but we resolve the bit
    ///      here so the capability check fires first and never leaks which
    ///      other selectors exist.
    function _erc20SelectorBit(bytes4 sel, address target) private pure returns (uint256) {
        if (sel == SEL_ERC20_TRANSFER) return BIT_TRANSFER;
        if (sel == SEL_ERC20_APPROVE)  return BIT_APPROVE;
        revert SelectorNotAllowed(sel, target);
    }

    // ──────────────────────────────────────────────────────────────────────────
    // Validators (ported from PortfolioValidationModule)
    // ──────────────────────────────────────────────────────────────────────────

    function _validateErc20(
        IPortfolioExecutorFactory factoryRef,
        bytes calldata data,
        address target,
        address spendToken,
        uint256 spendAmount
    ) private {
        if (data.length < 68) revert CalldataTooShortFor("erc20");
        bytes4 sel = bytes4(data[:4]);

        if (sel == SEL_ERC20_APPROVE) {
            address spender = address(uint160(uint256(bytes32(data[4:36]))));
            if (!factoryRef.isAllowedSpender(spender)) revert SpenderNotAllowed(spender);
        } else if (sel == SEL_ERC20_TRANSFER) {
            address to = address(uint160(uint256(bytes32(data[4:36]))));
            // Transfer recipients are scoped to the calling session key. Read the
            // recipient field here instead of threading it from the caller so non-
            // transfer paths (swap / bridge / stake / approve) don't pay for a
            // storage read they never use. The session key's SessionConfig slot 5
            // is already warm after `_validateSessionKeyState`, so this is a ~100
            // gas hit on the transfer path and zero on every other path.
            address allowedRecipient = _sessionKeys[msg.sender].allowedTransferRecipient;
            // If the key has no recipient (address(0)), it cannot transfer at all
            // even if bit 3 is set in allowedFunctions.
            if (allowedRecipient == address(0) || to != allowedRecipient) {
                revert TransferRecipientNotAllowedForKey(msg.sender, to);
            }

            // M-1: enforce token limits against the actual `amount` from calldata,
            // not just the runner-provided `spendAmount`. Without this, a runner that
            // passes `spendToken = address(0)` to `execute()` could push a transfer
            // using the executor's sitting balance (e.g., residue from a prior call)
            // without any limit check. We require:
            //   - the parsed `transferAmount` to clear `_enforceTokenLimits` for
            //     `(msg.sender, target)` — `target` is the ERC-20 contract itself —
            //   - and `transferAmount <= spendAmount` when the runner did declare a
            //     spend (to keep limit accounting consistent with what was pulled).
            uint256 transferAmount = uint256(bytes32(data[36:68]));
            _enforceTokenLimits(msg.sender, target, transferAmount);
            if (spendToken != address(0) && transferAmount > spendAmount) {
                revert TransferAmountExceedsSpendAmount(transferAmount, spendAmount);
            }
        } else if (sel == SEL_ERC20_TRANSFER_FROM) {
            revert SelectorNotAllowed(sel, target);
        } else {
            revert SelectorNotAllowed(sel, target);
        }
    }

    function _validatePermit2(IPortfolioExecutorFactory factoryRef, bytes calldata data, address target) private view {
        if (data.length < 68) revert CalldataTooShortFor("permit2");
        if (bytes4(data[:4]) != SEL_PERMIT2_APPROVE) revert SelectorNotAllowed(bytes4(data[:4]), target);
        // approve(address token, address spender, uint160 amount, uint48 expiration)
        // spender at offset 36
        address spender = address(uint160(uint256(bytes32(data[36:68]))));
        if (!factoryRef.isAllowedSpender(spender)) revert SpenderNotAllowed(spender);
    }

    function _validateUniswap(
        bytes calldata data,
        address wallet,
        address target,
        uint256 value,
        address spendToken,
        uint256 spendAmount,
        address wrappedNative_
    ) private pure {
        if (data.length < 100) revert CalldataTooShortFor("uniswap");
        bytes4 sel = bytes4(data[:4]);
        if (sel != SEL_UNISWAP_EXECUTE && sel != SEL_UNISWAP_EXECUTE_NO_DL) {
            revert SelectorNotAllowed(sel, target);
        }
        // Decode commands and inputs from calldata, then validate recipients.
        // `wrappedNative_` is pre-fetched by the caller (Wave 7c refactor) so
        // the DEC-033 output-pin / DEC-035 input-pin share the single
        // STATICCALL with the downstream `_enforceTokenLimits` on native value.
        (bytes memory commands, bytes[] memory inputs) = abi.decode(data[4:], (bytes, bytes[]));
        UniswapCommandParser.validateRecipients(
            commands, inputs, wallet, wrappedNative_, value, spendToken, spendAmount
        );
    }

    function _validateLZ(bytes calldata data, address wallet, address target) private pure {
        if (bytes4(data[:4]) != SEL_LZ_SEND) revert SelectorNotAllowed(bytes4(data[:4]), target);

        // L1: single length check covers everything we read below (up to offset 196).
        if (data.length < 196) revert CalldataTooShort();

        // Validate sendParam pointer == 128 (canonical).
        // Reject non-canonical encodings up front — with a non-standard offset, every
        // subsequent read (refund, to) could land in attacker-controlled bytes.
        uint256 sendParamPtr = uint256(bytes32(data[4:36]));
        if (sendParamPtr != 128) revert InvalidSendParamPointer(sendParamPtr);

        // H3: Validate refundAddress with explicit dirty-bits check. Even though
        // address(uint160(...)) would truncate, a non-zero upper half signals a
        // malformed calldata which we reject defensively.
        uint256 rawRefund = uint256(bytes32(data[100:132]));
        if (rawRefund >> 160 != 0) revert DirtyRecipientBits(bytes32(rawRefund));
        address refund = address(uint160(rawRefund));
        if (refund != wallet) revert RecipientNotAllowed(refund, wallet);

        // Validate SendParam.to (bytes32 at offset 164). Full 32-byte check because
        // LayerZero actually treats `to` as bytes32 on the wire.
        uint256 rawTo = uint256(bytes32(data[164:196]));
        if (rawTo >> 160 != 0) revert DirtyRecipientBits(bytes32(rawTo));
        address toAddr = address(uint160(rawTo));
        if (toAddr != wallet) revert RecipientNotAllowed(toAddr, wallet);
    }

    /// @dev Validate a `GENERIC_PARAM` call given a pre-fetched `SelectorConfig`.
    ///      Pulled out of `_validateCall` so the factory `getSelector` lookup is
    ///      shared with the capability-bit derivation (DEC-030) — one SLOAD per
    ///      call instead of two.
    function _validateGenericWithConfig(
        IPortfolioExecutorFactory.SelectorConfig memory cfg,
        bytes calldata data,
        address wallet
    ) private pure {
        // Validate first recipient. Dirty-bits check is applied unconditionally —
        // whether the on-wire type is `address` or `bytes32`. For an `address`-typed
        // field `raw >> 160 != 0` only occurs on a crafted non-canonical encoding
        // where the low 160 bits equal `wallet` but the upper bits encode an
        // attacker-controlled value; for a `bytes32`-typed field (e.g. CCTP
        // `mintRecipient`) the upper bits survive on-chain and would route funds to
        // the wrong address on the destination leg — in both cases we reject up front.
        uint256 off1 = uint256(cfg.offset1);
        if (data.length < off1 + 32) revert CalldataTooShortFor("generic:offset1");
        uint256 raw1 = uint256(bytes32(data[off1:off1 + 32]));
        if (raw1 >> 160 != 0) revert DirtyRecipientBits(bytes32(raw1));
        address recipient1 = address(uint160(raw1));
        if (recipient1 != wallet) revert RecipientNotAllowed(recipient1, wallet);

        // Validate second recipient (if present). Same dirty-bits guard as above.
        if (cfg.offset2 > 0) {
            uint256 off2 = uint256(cfg.offset2);
            if (data.length < off2 + 32) revert CalldataTooShortFor("generic:offset2");
            uint256 raw2 = uint256(bytes32(data[off2:off2 + 32]));
            if (raw2 >> 160 != 0) revert DirtyRecipientBits(bytes32(raw2));
            address recipient2 = address(uint160(raw2));
            if (recipient2 != wallet) revert RecipientNotAllowed(recipient2, wallet);
        }
    }

    // ──────────────────────────────────────────────────────────────────────────
    // DEC-025 / DEC-026 / DEC-036 — Pre-approved 1inch orders (EIP-1271 maker)
    //
    // Session key signs a per-executor digest (binding `orderHash` + `deadline`)
    // off-chain, calls `approveOrder` on-chain, then the runner posts the order
    // to the off-chain relayer (Avenia). When a taker fills it, 1inch LOP calls
    // `executor.isValidSignature(hash, _)` — which returns the EIP-1271 magic
    // value iff:
    //   (a) the hash was pre-approved on this executor,
    //   (b) the factory is not paused, and
    //   (c) the approver session key is still valid (not revoked / expired).
    //
    // DEC-036 (Wave 7d): dropped the previous gate "caller is a whitelisted
    // signing contract" so off-chain relayers can `eth_call` isValidSignature
    // from their own server addresses. The enforcing gate at fill time is the
    // per-(makerAsset, verifyingContract) Permit2 allowance granted below, not
    // the msg.sender of a pure view call. See the comment block on
    // `isValidSignature` for the full security argument and its load-bearing
    // invariants.
    //
    // Tokens are pulled from the owner into the executor during `approveOrder`.
    // DEC-037 (Wave 7e): multiple live orders on the same (makerAsset,
    // verifyingContract) slot are allowed — approveOrder INCREMENTS the Permit2
    // allowance by `order.makingAmount` and cancelOrder DECREMENTS it by the
    // cancelled order's unfilled portion (read via `rawRemainingInvalidatorForOrder`
    // on the signing contract). Expiration is `max(currentExp, deadline)`.
    // ──────────────────────────────────────────────────────────────────────────

    /// @inheritdoc IPortfolioExecutor
    function approveOrder(
        Order calldata order,
        address verifyingContract,
        uint48 deadline,
        bytes calldata sessionKeySig
    )
        external override
        whenFactoryNotPaused
        nonReentrant
    {
        _validateSessionKeyState();
        _requireFunctionBit(BIT_SWAP);

        // Structural gates: maker must be this executor; receiver must be the owner.
        // These two are the canonical on-chain invariants — if either fails, the
        // attacker's crafted order is rejected.
        if (order.maker != address(this)) revert OrderMakerNotExecutor(order.maker);
        if (order.receiver != _owner) revert ReceiverNotOwner(order.receiver, _owner);

        // makerTraits constraints (v1): require USE_PERMIT2; forbid callbacks and
        // extension data so 1inch never re-enters us mid-fill with arbitrary payloads.
        if (!_isValidMakerTraits(order.makerTraits)) revert InvalidMakerTraits(order.makerTraits);

        // DEC-026: reject past / zero deadlines up front — a zero deadline is
        // Permit2-version-dependent (treated as "expired" by canonical Permit2,
        // but relying on that is fragile) and a past deadline would leave
        // Permit2 refusing the fill. Either way, clearer to revert here.
        if (deadline <= block.timestamp) revert DeadlineNotInFuture(deadline, block.timestamp);

        // DEC-026 fix for M-1: guard against silent truncation of the Permit2
        // allowance amount. Only reachable for 18-decimal tokens with exotic
        // limit configs, but the cost of the check is one comparison.
        if (order.makingAmount > type(uint160).max) revert MakingAmountTooLarge(order.makingAmount);

        // Signing contract whitelist. DEC-026: the factory now also stores the
        // Order typehash per signing contract, so the executor never hardcodes a
        // 1inch-version-specific constant. A zero domainSeparator means the
        // contract isn't whitelisted at all; both fields are required to be
        // non-zero at factory-construction time.
        IPortfolioExecutorFactory.SigningContractConfig memory sc =
            IPortfolioExecutorFactory(_factory).getSigningContract(verifyingContract);
        if (sc.domainSeparator == bytes32(0)) revert SigningContractNotWhitelisted(verifyingContract);

        // DEC-037 (Wave 7e): removed the "one live order per slot" gate. Now N
        // concurrent orders on the same (makerAsset, verifyingContract) pair can
        // coexist — the Permit2 allowance below INCREMENTS by makingAmount instead
        // of SETTING to it, so sibling orders accumulate their commitments in the
        // same Permit2 slot. This unblocks long-running offramps (e.g. Avenia up
        // to 24h for high-value BRLA) that previously starved unrelated swaps on
        // the same token via the executor.

        // Recompute the 1inch Order hash using the per-signing-contract typehash
        // and domain separator. If either field drifts from the live contract,
        // no fill will ever match — the integration test on a fork is the
        // mandatory guard (GAP-017).
        bytes32 orderHash = _computeOrderHash(order, sc.orderTypehash, sc.domainSeparator);

        // DEC-026 fix for H-6 and M-2: the session key signs a digest bound to
        // THIS executor (chainId + address(this)) AND the deadline. A captured
        // signature therefore cannot be replayed against another deadline, nor
        // cross-replayed as a 1inch maker signature on an EOA path.
        bytes32 sessionKeyDigest = MessageHashUtils.toTypedDataHash(
            _domainSeparator,
            keccak256(abi.encode(APPROVE_ORDER_TYPEHASH, orderHash, uint256(deadline)))
        );
        (address recovered, ECDSA.RecoverError err, ) = ECDSA.tryRecover(sessionKeyDigest, sessionKeySig);
        if (err != ECDSA.RecoverError.NoError || recovered != msg.sender) {
            revert InvalidSessionKeySignature(msg.sender, recovered);
        }

        // Reject re-approval of the same hash — either the order is already
        // approved (no-op) or it's been cancelled and shouldn't be revived.
        if (_orderApprover[orderHash].approver != address(0)) revert OrderAlreadyApproved(orderHash);

        // Enforce the session key's per-token spending limits on this specific
        // order's makingAmount. Same accounting as `_pullAndApprove` in
        // `execute()`, but triggered before the token pull here.
        _enforceTokenLimits(msg.sender, order.makerAsset, order.makingAmount);

        // Pull makerAsset from the owner into the executor. Owner must have
        // pre-approved the executor (standard onboarding per DEC-007, DEC-015).
        IERC20(order.makerAsset).safeTransferFrom(_owner, address(this), order.makingAmount);

        // DEC-026 fix for M-5 (gas): only refresh the ERC-20 → Permit2 allowance
        // when it isn't already at max. After the first approveOrder for a given
        // makerAsset, this is a no-op except for a single SLOAD + equality check.
        if (IERC20(order.makerAsset).allowance(address(this), PERMIT2) != type(uint256).max) {
            IERC20(order.makerAsset).forceApprove(PERMIT2, type(uint256).max);
        }

        // DEC-037: INCREMENT the Permit2 allowance by `makingAmount` (not SET).
        // The invariant maintained: `Permit2.allowance(executor, makerAsset,
        // verifyingContract).amount == Σ unfilled makingAmounts of live orders
        // on this slot`. Fills auto-decrement the Permit2 slot; `cancelOrder`
        // decrements it by the cancelled order's still-unfilled amount (read
        // from the signing contract's `rawRemainingInvalidatorForOrder`).
        //
        // Expiration coordination: take the MAX of the current Permit2
        // expiration and the new order's deadline. This ensures the allowance
        // stays live long enough for every live order on the slot, but also
        // means residual allowance can outlive an individual cancelled order
        // until the longest-still-alive deadline. That residual is harmless —
        // see DEC-037 invariants I37.a/b/c.
        (uint160 currentAmount, uint48 currentExp, ) = IPermit2Minimal(PERMIT2)
            .allowance(address(this), order.makerAsset, verifyingContract);
        uint256 newAmount = uint256(currentAmount) + order.makingAmount;
        if (newAmount > type(uint160).max) revert BalanceTooLargeForPermit2(newAmount);
        uint48 newExp = currentExp > deadline ? currentExp : deadline;
        IPermit2Minimal(PERMIT2).approve(
            order.makerAsset,
            verifyingContract,
            uint160(newAmount),
            newExp
        );

        // Record the approval. `makingAmount` is stored so that `cancelOrder`
        // has a fallback if the signing contract's raw-invalidator slot is
        // still zero (order was approved but never filled) — see DEC-037.
        _orderApprover[orderHash] = ApprovedOrderInfo({
            approver: msg.sender,
            makerAsset: order.makerAsset,
            verifyingContract: verifyingContract,
            makingAmount: order.makingAmount
        });

        emit OrderApproved(
            msg.sender,
            orderHash,
            verifyingContract,
            order.makerAsset,
            order.makingAmount,
            uint256(deadline)
        );

        _updateSessionKeyPost(1 << BIT_SWAP);
    }

    /// @inheritdoc IPortfolioExecutor
    function cancelOrder(bytes32 orderHash)
        external override
        whenFactoryNotPaused
        nonReentrant
    {
        ApprovedOrderInfo memory info = _orderApprover[orderHash];
        if (info.approver == address(0)) revert OrderNotApproved(orderHash);

        // Original approver can cancel, or the owner can (owner override for
        // ops + compromised-key recovery).
        if (msg.sender != info.approver && msg.sender != _owner) {
            revert NotAuthorizedToCancel(msg.sender, info.approver);
        }

        // Clear the approval record BEFORE any external call (defensive
        // ordering; both Permit2.approve and the LOP view are side-effect-free
        // by spec but we stick to CEI regardless).
        delete _orderApprover[orderHash];

        // DEC-037: compute how much of this order is still UNFILLED and
        // decrement the shared Permit2 allowance by exactly that amount. Do
        // NOT zero the slot — sibling live orders on the same slot still need
        // their share of the allowance. Do NOT touch the expiration — siblings
        // coordinate expiration via max at approve-time.
        //
        // Decoding `rawRemainingInvalidatorForOrder` per 1inch LOP v4 storage:
        //   raw == 0  → never filled → unfilled = stored makingAmount
        //   raw != 0  → unfilled = ~raw (bitwise NOT). For a fully-filled order
        //               raw == type(uint256).max, so unfilled = ~max = 0.
        //
        // Low-level `staticcall` (not Solidity's `try`) because Solidity 0.8's
        // high-level call inserts an `extcodesize > 0` guard that reverts with
        // "call to non-contract address" before try/catch can fire — and some
        // tests (and any whitelisted signing contract that doesn't expose this
        // selector) legitimately trip that path. The fallback of
        // `unfilled = info.makingAmount` over-decrements relative to true
        // unfilled, preserving the invariant `Permit2.allowance ≥ Σ remaining
        // unfilled` across the lifecycle.
        uint256 unfilled;
        (bool ok, bytes memory data) = info.verifyingContract.staticcall(
            abi.encodeWithSelector(
                IOneInchLOPMinimal.rawRemainingInvalidatorForOrder.selector,
                address(this),
                orderHash
            )
        );
        // Accept `data.length >= 32` (not strict equality) so a future LOP
        // release that returns a tuple `(uint256, ...)` still decodes the raw
        // invalidator from the first 32 bytes. `abi.decode(data, (uint256))`
        // happily consumes just the prefix. `data.length == 0` (EOA / missing
        // selector / low-level-call fail) still falls to the `else` branch.
        // The `if (unfilled > info.makingAmount)` cap below is the load-bearing
        // safety floor against a misbehaving signing contract returning an
        // arbitrary uint256 — bounds Permit2 decrement to ≤ this order's share.
        if (ok && data.length >= 32) {
            uint256 raw = abi.decode(data, (uint256));
            unfilled = (raw == 0) ? info.makingAmount : uint256(~raw);
            if (unfilled > info.makingAmount) unfilled = info.makingAmount;
        } else {
            unfilled = info.makingAmount;
        }

        // Decrement the Permit2 allowance by `unfilled`. Underflow-safe because
        // Permit2's own decrement on fills already subtracted what was spent;
        // the remainder must be ≥ unfilled by I37.a.
        if (unfilled > 0) {
            (uint160 currentAmount, uint48 currentExp, ) = IPermit2Minimal(PERMIT2)
                .allowance(address(this), info.makerAsset, info.verifyingContract);
            uint160 newAmount = currentAmount >= uint160(unfilled)
                ? currentAmount - uint160(unfilled)
                : 0;
            IPermit2Minimal(PERMIT2).approve(
                info.makerAsset,
                info.verifyingContract,
                newAmount,
                currentExp
            );
        }

        emit OrderCancelled(msg.sender, orderHash, info.makerAsset, info.verifyingContract);
    }

    /// @inheritdoc IPortfolioExecutor
    function isValidSignature(bytes32 hash, bytes calldata /*signature*/)
        external view override returns (bytes4)
    {
        // Three gates (Wave 7d / DEC-036: dropped the msg.sender caller-
        // whitelist check from DEC-026's original four-gate set):
        //   1) The hash must have been pre-approved on-chain via approveOrder.
        //   2) The factory must not be paused. Without this, pausing the factory
        //      cannot stop fills of already-approved orders — contradicting the
        //      break-glass intent of DEC-021 M-2.
        //   3) The approver session key must still be valid by expiry / revocation.
        //      Revocation is the operational response to session-key compromise
        //      (DEC-024); without this check, revocation alone leaves the
        //      approver's orders fillable.
        //
        // DEC-036 rationale for dropping the original gate 4:
        //   Off-chain relayers (Avenia, 1inch orderbook, explorers) eth_call
        //   `isValidSignature` from their own server addresses as a pre-fill
        //   sanity check. The original gate 4 rejected all those callers,
        //   silently breaking the offramp integration even when everything
        //   on-chain was correct (order approved, sig stored, session valid).
        //
        //   Security argument (narrower than it looks — read before editing):
        //   `isValidSignature` is a pure read. The magic return value is only
        //   exploitable by a caller who can ALSO move tokens, which for the
        //   current deployment requires a live Permit2 AllowanceTransfer slot
        //   `(makerAsset, verifyingContract)` granted during approveOrder.
        //   That spender is bound to a factory-whitelisted signing contract
        //   (today: only 1inch LOP v4). Permit2 enforces the per-spender
        //   allowance at transferFrom time, so a rogue caller that gets magic
        //   from this view cannot convert it into a token movement.
        //
        //   Load-bearing invariants (DEC-036):
        //     I36.a) The executor grants Permit2 AllowanceTransfer ONLY to
        //            factory-whitelisted signing contracts, ONLY in
        //            approveOrder, ONLY for `Order.makingAmount` bounded by
        //            `deadline`. No other call-site grants Permit2 allowance
        //            to any non-whitelisted address.
        //     I36.b) The executor does not hold any persistent classic ERC-20
        //            allowance to non-Permit2 addresses (per-call allowances
        //            in execute/executeBatch are reset to 0 post-call).
        //     I36.c) Any new EIP-1271 consumer added to `_signingContracts`
        //            MUST be audited to prove its signed digest binds the
        //            downstream token-movement spender to a whitelisted
        //            address — matching 1inch LOP v4's AllowanceTransfer
        //            shape. Consumers that use Permit2 SignatureTransfer with
        //            EIP-1271 owner validation REQUIRE a separate review:
        //            with DEC-036 they are no longer gated by msg.sender on
        //            `isValidSignature`, only by hash-space disjointness
        //            (cryptographic, not access-control).
        //   If any of I36.{a,b,c} is violated by a future change, the DEC-036
        //   argument collapses and the removed caller gate must be restored
        //   or replaced with an equivalent check.
        //
        // Intentionally NOT gating on `usedFunctions` here -- ONE_TIME keys
        // are the designated offramp profile (DEC-005): they can approve
        // exactly one order and that order MUST still be fillable. The
        // per-bit burn in `_requireFunctionBit` prevents the key from approving
        // a SECOND order (BIT_SWAP is in `usedFunctions` post-approveOrder),
        // but fills of the single approved order are independent and expected.
        // See DEC-027 (original rationale with pre-DEC-038 `used` flag) and
        // DEC-038 (per-bit redefinition that preserves the same guarantee:
        // NO auto-revoke on full burn, so `revoked` stays false and this gate
        // keeps returning MAGIC for the single approved order).
        //
        // Return the `0xffffffff` sentinel instead of reverting on any gate —
        // some LOP paths dislike reverts inside EIP-1271.
        ApprovedOrderInfo storage info = _orderApprover[hash];
        if (info.approver == address(0)) return EIP1271_INVALID_VALUE;
        if (Pausable(_factory).paused()) return EIP1271_INVALID_VALUE;

        SessionConfig storage sk = _sessionKeys[info.approver];
        if (sk.expiresAt == 0) return EIP1271_INVALID_VALUE;
        if (sk.revoked) return EIP1271_INVALID_VALUE;
        if (block.timestamp > sk.expiresAt) return EIP1271_INVALID_VALUE;

        return EIP1271_MAGIC_VALUE;
    }

    /// @dev Check `makerTraits` flags against DEC-026 + DEC-037 constraints:
    ///      - USE_PERMIT2 must be set (we rely on Permit2 to pull tokens out of
    ///        the executor at fill time)
    ///      - PRE/POST_INTERACTION must be unset (no callback surface)
    ///      - HAS_EXTENSION must be unset (no extension data accepted)
    ///      - ALLOW_MULTIPLE_FILLS must be set (DEC-037 — forces every order
    ///        through LOP's per-orderHash `_remainingInvalidator`, keyed by
    ///        hash rather than by `nonceOrEpoch`. Guarantees no cross-order
    ///        `_bitInvalidator` collision in the concurrent-order model, and
    ///        gives `cancelOrder` a deterministic `rawRemainingInvalidatorForOrder`
    ///        read to decrement Permit2 by the exact unfilled amount)
    ///      - UNWRAP_WETH must be unset (DEC-037 — flag would route the Permit2
    ///        pull through WETH.withdraw, and our executor never holds WETH as
    ///        an intermediary; the flag can only misbehave here)
    ///      - NO_PARTIAL_FILLS must be unset (DEC-037 post-audit fix — LOP v4
    ///        treats `useBitInvalidator = NO_PARTIAL_FILLS || !ALLOW_MULTIPLE_FILLS`,
    ///        so the combination `NO_PARTIAL_FILLS | ALLOW_MULTIPLE_FILLS` would
    ///        still route the order through `_bitInvalidator`, re-opening the
    ///        `nonceOrEpoch` collision surface we removed AND breaking cancel's
    ///        `rawRemainingInvalidatorForOrder` read path)
    ///
    ///      Other bits (order-expiration packing, nonceOrEpoch) are runner-
    ///      chosen and enforced by 1inch itself at fill time.
    function _isValidMakerTraits(uint256 traits) private pure returns (bool) {
        uint256 forbidden = MAKER_TRAITS_PRE_INTERACTION_FLAG
                          | MAKER_TRAITS_POST_INTERACTION_FLAG
                          | MAKER_TRAITS_HAS_EXTENSION_FLAG
                          | MAKER_TRAITS_UNWRAP_WETH_FLAG
                          | MAKER_TRAITS_NO_PARTIAL_FILLS_FLAG;
        if (traits & MAKER_TRAITS_USE_PERMIT2_FLAG == 0) return false;
        if (traits & MAKER_TRAITS_ALLOW_MULTIPLE_FILLS_FLAG == 0) return false;
        if (traits & forbidden != 0) return false;
        return true;
    }

    /// @dev Compute the EIP-712 hash of a 1inch LOP v4 Order using the per-
    ///      signing-contract typehash and domain separator (DEC-026). Must
    ///      produce the same hash 1inch computes at fill time — if the typehash
    ///      or domainSeparator in the factory entry diverges from the live 1inch
    ///      contract, `isValidSignature` will never see a matching key. GAP-017
    ///      mandates a forked-mainnet test to bind these values before deploy.
    function _computeOrderHash(
        Order calldata order,
        bytes32 orderTypehash,
        bytes32 domainSeparator
    ) private pure returns (bytes32) {
        bytes32 structHash = keccak256(abi.encode(
            orderTypehash,
            order.salt,
            order.maker,
            order.receiver,
            order.makerAsset,
            order.takerAsset,
            order.makingAmount,
            order.takingAmount,
            order.makerTraits
        ));
        return MessageHashUtils.toTypedDataHash(domainSeparator, structHash);
    }

    // ──────────────────────────────────────────────────────────────────────────
    // Rescue — onlyOwner
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice Rescue ERC-20 tokens stuck in the executor. Always sends to owner.
    /// @dev M-2: subject to the factory pause. If the Safe/guardian detects a
    ///      compromised owner EOA and pauses the factory, rescue is blocked so
    ///      the attacker cannot drain the proxy before the owner can be rotated.
    ///      After unpause the legitimate owner resumes rescue normally.
    function rescueTokens(address token, uint256 amount) external override whenFactoryNotPaused onlyOwner {
        IERC20(token).safeTransfer(_owner, amount);
        emit TokensRescued(token, _owner, amount);
    }

    /// @notice Rescue native ETH stuck in the executor. Always sends to owner.
    /// @dev Subject to the factory pause for the same reason as `rescueTokens`.
    function rescueNative(uint256 amount) external override whenFactoryNotPaused onlyOwner {
        (bool success,) = payable(_owner).call{value: amount}("");
        if (!success) revert NativeTransferFailed();
        emit NativeRescued(_owner, amount);
    }

    // ──────────────────────────────────────────────────────────────────────────
    // View functions
    // ──────────────────────────────────────────────────────────────────────────

    function owner() external view override returns (address) { return _owner; }
    function factory() external view override returns (address) { return _factory; }

    function getSessionKey(address key) external view override returns (SessionConfig memory) {
        return _sessionKeys[key];
    }

    function isSessionKeyValid(address key) external view override returns (bool) {
        SessionConfig storage config = _sessionKeys[key];
        if (config.expiresAt == 0) return false;
        if (config.revoked) return false;
        if (block.timestamp > config.expiresAt) return false;
        // DEC-038: a ONE_TIME key is "fully burnt" only when every bit granted
        // at creation has been consumed. Use `isSessionKeyValidForBit` for a
        // per-capability question.
        if (config.keyType == KeyType.ONE_TIME) {
            uint256 stillAvailable = config.allowedFunctions & ~config.usedFunctions;
            if (stillAvailable == 0) return false;
        }
        return true;
    }

    /// @inheritdoc IPortfolioExecutor
    function isSessionKeyValidForBit(address key, uint256 bit) external view override returns (bool) {
        // Solidity 0.8 evaluates `1 << 256` to 0 (no revert) — without this
        // guard, the subsequent mask checks would both trivially pass and the
        // function would return true for a nonexistent bit.
        if (bit >= 256) return false;
        SessionConfig storage config = _sessionKeys[key];
        if (config.expiresAt == 0) return false;
        if (config.revoked) return false;
        if (block.timestamp > config.expiresAt) return false;
        if ((config.allowedFunctions & (1 << bit)) == 0) return false;
        if (config.keyType == KeyType.ONE_TIME &&
            (config.usedFunctions & (1 << bit)) != 0) return false;
        if (config.keyType == KeyType.PERSISTENT &&
            config.cooldown > 0 &&
            config.lastExecution != 0) {
            uint256 nextAllowed = config.lastExecution + config.cooldown;
            if (block.timestamp < nextAllowed) return false;
        }
        return true;
    }

    /// @notice DEC-026 — read the approval record for a given order hash.
    ///         Returns zeroed struct if the hash has never been approved or has
    ///         been cancelled.
    function getApprovedOrder(bytes32 orderHash) external view override returns (ApprovedOrderView memory) {
        ApprovedOrderInfo storage info = _orderApprover[orderHash];
        return ApprovedOrderView({
            approver: info.approver,
            makerAsset: info.makerAsset,
            verifyingContract: info.verifyingContract,
            makingAmount: info.makingAmount
        });
    }

    /// @notice DEC-026 — this executor's own EIP-712 domain separator. Used by
    ///         runners to construct the session-key signature digest off-chain.
    function DOMAIN_SEPARATOR() external view override returns (bytes32) { return _domainSeparator; }

    // ──────────────────────────────────────────────────────────────────────────
    // Native ETH
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice Accept native ETH (needed for LayerZero refunds, Uniswap ETH swaps).
    receive() external payable {}
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/token/ERC20/IERC20.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.4.0) (token/ERC20/IERC20.sol)

pragma solidity >=0.4.16;

/**
 * @dev Interface of the ERC-20 standard as defined in the ERC.
 */
interface IERC20 {
    /**
     * @dev Emitted when `value` tokens are moved from one account (`from`) to
     * another (`to`).
     *
     * Note that `value` may be zero.
     */
    event Transfer(address indexed from, address indexed to, uint256 value);

    /**
     * @dev Emitted when the allowance of a `spender` for an `owner` is set by
     * a call to {approve}. `value` is the new allowance.
     */
    event Approval(address indexed owner, address indexed spender, uint256 value);

    /**
     * @dev Returns the value of tokens in existence.
     */
    function totalSupply() external view returns (uint256);

    /**
     * @dev Returns the value of tokens owned by `account`.
     */
    function balanceOf(address account) external view returns (uint256);

    /**
     * @dev Moves a `value` amount of tokens from the caller's account to `to`.
     *
     * Returns a boolean value indicating whether the operation succeeded.
     *
     * Emits a {Transfer} event.
     */
    function transfer(address to, uint256 value) external returns (bool);

    /**
     * @dev Returns the remaining number of tokens that `spender` will be
     * allowed to spend on behalf of `owner` through {transferFrom}. This is
     * zero by default.
     *
     * This value changes when {approve} or {transferFrom} are called.
     */
    function allowance(address owner, address spender) external view returns (uint256);

    /**
     * @dev Sets a `value` amount of tokens as the allowance of `spender` over the
     * caller's tokens.
     *
     * Returns a boolean value indicating whether the operation succeeded.
     *
     * IMPORTANT: Beware that changing an allowance with this method brings the risk
     * that someone may use both the old and the new allowance by unfortunate
     * transaction ordering. One possible solution to mitigate this race
     * condition is to first reduce the spender's allowance to 0 and set the
     * desired value afterwards:
     * https://github.com/ethereum/EIPs/issues/20#issuecomment-263524729
     *
     * Emits an {Approval} event.
     */
    function approve(address spender, uint256 value) external returns (bool);

    /**
     * @dev Moves a `value` amount of tokens from `from` to `to` using the
     * allowance mechanism. `value` is then deducted from the caller's
     * allowance.
     *
     * Returns a boolean value indicating whether the operation succeeded.
     *
     * Emits a {Transfer} event.
     */
    function transferFrom(address from, address to, uint256 value) external returns (bool);
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/token/ERC20/utils/SafeERC20.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.5.0) (token/ERC20/utils/SafeERC20.sol)

pragma solidity ^0.8.20;

import {IERC20} from "../IERC20.sol";
import {IERC1363} from "../../../interfaces/IERC1363.sol";

/**
 * @title SafeERC20
 * @dev Wrappers around ERC-20 operations that throw on failure (when the token
 * contract returns false). Tokens that return no value (and instead revert or
 * throw on failure) are also supported, non-reverting calls are assumed to be
 * successful.
 * To use this library you can add a `using SafeERC20 for IERC20;` statement to your contract,
 * which allows you to call the safe operations as `token.safeTransfer(...)`, etc.
 */
library SafeERC20 {
    /**
     * @dev An operation with an ERC-20 token failed.
     */
    error SafeERC20FailedOperation(address token);

    /**
     * @dev Indicates a failed `decreaseAllowance` request.
     */
    error SafeERC20FailedDecreaseAllowance(address spender, uint256 currentAllowance, uint256 requestedDecrease);

    /**
     * @dev Transfer `value` amount of `token` from the calling contract to `to`. If `token` returns no value,
     * non-reverting calls are assumed to be successful.
     */
    function safeTransfer(IERC20 token, address to, uint256 value) internal {
        if (!_safeTransfer(token, to, value, true)) {
            revert SafeERC20FailedOperation(address(token));
        }
    }

    /**
     * @dev Transfer `value` amount of `token` from `from` to `to`, spending the approval given by `from` to the
     * calling contract. If `token` returns no value, non-reverting calls are assumed to be successful.
     */
    function safeTransferFrom(IERC20 token, address from, address to, uint256 value) internal {
        if (!_safeTransferFrom(token, from, to, value, true)) {
            revert SafeERC20FailedOperation(address(token));
        }
    }

    /**
     * @dev Variant of {safeTransfer} that returns a bool instead of reverting if the operation is not successful.
     */
    function trySafeTransfer(IERC20 token, address to, uint256 value) internal returns (bool) {
        return _safeTransfer(token, to, value, false);
    }

    /**
     * @dev Variant of {safeTransferFrom} that returns a bool instead of reverting if the operation is not successful.
     */
    function trySafeTransferFrom(IERC20 token, address from, address to, uint256 value) internal returns (bool) {
        return _safeTransferFrom(token, from, to, value, false);
    }

    /**
     * @dev Increase the calling contract's allowance toward `spender` by `value`. If `token` returns no value,
     * non-reverting calls are assumed to be successful.
     *
     * IMPORTANT: If the token implements ERC-7674 (ERC-20 with temporary allowance), and if the "client"
     * smart contract uses ERC-7674 to set temporary allowances, then the "client" smart contract should avoid using
     * this function. Performing a {safeIncreaseAllowance} or {safeDecreaseAllowance} operation on a token contract
     * that has a non-zero temporary allowance (for that particular owner-spender) will result in unexpected behavior.
     */
    function safeIncreaseAllowance(IERC20 token, address spender, uint256 value) internal {
        uint256 oldAllowance = token.allowance(address(this), spender);
        forceApprove(token, spender, oldAllowance + value);
    }

    /**
     * @dev Decrease the calling contract's allowance toward `spender` by `requestedDecrease`. If `token` returns no
     * value, non-reverting calls are assumed to be successful.
     *
     * IMPORTANT: If the token implements ERC-7674 (ERC-20 with temporary allowance), and if the "client"
     * smart contract uses ERC-7674 to set temporary allowances, then the "client" smart contract should avoid using
     * this function. Performing a {safeIncreaseAllowance} or {safeDecreaseAllowance} operation on a token contract
     * that has a non-zero temporary allowance (for that particular owner-spender) will result in unexpected behavior.
     */
    function safeDecreaseAllowance(IERC20 token, address spender, uint256 requestedDecrease) internal {
        unchecked {
            uint256 currentAllowance = token.allowance(address(this), spender);
            if (currentAllowance < requestedDecrease) {
                revert SafeERC20FailedDecreaseAllowance(spender, currentAllowance, requestedDecrease);
            }
            forceApprove(token, spender, currentAllowance - requestedDecrease);
        }
    }

    /**
     * @dev Set the calling contract's allowance toward `spender` to `value`. If `token` returns no value,
     * non-reverting calls are assumed to be successful. Meant to be used with tokens that require the approval
     * to be set to zero before setting it to a non-zero value, such as USDT.
     *
     * NOTE: If the token implements ERC-7674, this function will not modify any temporary allowance. This function
     * only sets the "standard" allowance. Any temporary allowance will remain active, in addition to the value being
     * set here.
     */
    function forceApprove(IERC20 token, address spender, uint256 value) internal {
        if (!_safeApprove(token, spender, value, false)) {
            if (!_safeApprove(token, spender, 0, true)) revert SafeERC20FailedOperation(address(token));
            if (!_safeApprove(token, spender, value, true)) revert SafeERC20FailedOperation(address(token));
        }
    }

    /**
     * @dev Performs an {ERC1363} transferAndCall, with a fallback to the simple {ERC20} transfer if the target has no
     * code. This can be used to implement an {ERC721}-like safe transfer that relies on {ERC1363} checks when
     * targeting contracts.
     *
     * Reverts if the returned value is other than `true`.
     */
    function transferAndCallRelaxed(IERC1363 token, address to, uint256 value, bytes memory data) internal {
        if (to.code.length == 0) {
            safeTransfer(token, to, value);
        } else if (!token.transferAndCall(to, value, data)) {
            revert SafeERC20FailedOperation(address(token));
        }
    }

    /**
     * @dev Performs an {ERC1363} transferFromAndCall, with a fallback to the simple {ERC20} transferFrom if the target
     * has no code. This can be used to implement an {ERC721}-like safe transfer that relies on {ERC1363} checks when
     * targeting contracts.
     *
     * Reverts if the returned value is other than `true`.
     */
    function transferFromAndCallRelaxed(
        IERC1363 token,
        address from,
        address to,
        uint256 value,
        bytes memory data
    ) internal {
        if (to.code.length == 0) {
            safeTransferFrom(token, from, to, value);
        } else if (!token.transferFromAndCall(from, to, value, data)) {
            revert SafeERC20FailedOperation(address(token));
        }
    }

    /**
     * @dev Performs an {ERC1363} approveAndCall, with a fallback to the simple {ERC20} approve if the target has no
     * code. This can be used to implement an {ERC721}-like safe transfer that rely on {ERC1363} checks when
     * targeting contracts.
     *
     * NOTE: When the recipient address (`to`) has no code (i.e. is an EOA), this function behaves as {forceApprove}.
     * Oppositely, when the recipient address (`to`) has code, this function only attempts to call {ERC1363-approveAndCall}
     * once without retrying, and relies on the returned value to be true.
     *
     * Reverts if the returned value is other than `true`.
     */
    function approveAndCallRelaxed(IERC1363 token, address to, uint256 value, bytes memory data) internal {
        if (to.code.length == 0) {
            forceApprove(token, to, value);
        } else if (!token.approveAndCall(to, value, data)) {
            revert SafeERC20FailedOperation(address(token));
        }
    }

    /**
     * @dev Imitates a Solidity `token.transfer(to, value)` call, relaxing the requirement on the return value: the
     * return value is optional (but if data is returned, it must not be false).
     *
     * @param token The token targeted by the call.
     * @param to The recipient of the tokens
     * @param value The amount of token to transfer
     * @param bubble Behavior switch if the transfer call reverts: bubble the revert reason or return a false boolean.
     */
    function _safeTransfer(IERC20 token, address to, uint256 value, bool bubble) private returns (bool success) {
        bytes4 selector = IERC20.transfer.selector;

        assembly ("memory-safe") {
            let fmp := mload(0x40)
            mstore(0x00, selector)
            mstore(0x04, and(to, shr(96, not(0))))
            mstore(0x24, value)
            success := call(gas(), token, 0, 0x00, 0x44, 0x00, 0x20)
            // if call success and return is true, all is good.
            // otherwise (not success or return is not true), we need to perform further checks
            if iszero(and(success, eq(mload(0x00), 1))) {
                // if the call was a failure and bubble is enabled, bubble the error
                if and(iszero(success), bubble) {
                    returndatacopy(fmp, 0x00, returndatasize())
                    revert(fmp, returndatasize())
                }
                // if the return value is not true, then the call is only successful if:
                // - the token address has code
                // - the returndata is empty
                success := and(success, and(iszero(returndatasize()), gt(extcodesize(token), 0)))
            }
            mstore(0x40, fmp)
        }
    }

    /**
     * @dev Imitates a Solidity `token.transferFrom(from, to, value)` call, relaxing the requirement on the return
     * value: the return value is optional (but if data is returned, it must not be false).
     *
     * @param token The token targeted by the call.
     * @param from The sender of the tokens
     * @param to The recipient of the tokens
     * @param value The amount of token to transfer
     * @param bubble Behavior switch if the transfer call reverts: bubble the revert reason or return a false boolean.
     */
    function _safeTransferFrom(
        IERC20 token,
        address from,
        address to,
        uint256 value,
        bool bubble
    ) private returns (bool success) {
        bytes4 selector = IERC20.transferFrom.selector;

        assembly ("memory-safe") {
            let fmp := mload(0x40)
            mstore(0x00, selector)
            mstore(0x04, and(from, shr(96, not(0))))
            mstore(0x24, and(to, shr(96, not(0))))
            mstore(0x44, value)
            success := call(gas(), token, 0, 0x00, 0x64, 0x00, 0x20)
            // if call success and return is true, all is good.
            // otherwise (not success or return is not true), we need to perform further checks
            if iszero(and(success, eq(mload(0x00), 1))) {
                // if the call was a failure and bubble is enabled, bubble the error
                if and(iszero(success), bubble) {
                    returndatacopy(fmp, 0x00, returndatasize())
                    revert(fmp, returndatasize())
                }
                // if the return value is not true, then the call is only successful if:
                // - the token address has code
                // - the returndata is empty
                success := and(success, and(iszero(returndatasize()), gt(extcodesize(token), 0)))
            }
            mstore(0x40, fmp)
            mstore(0x60, 0)
        }
    }

    /**
     * @dev Imitates a Solidity `token.approve(spender, value)` call, relaxing the requirement on the return value:
     * the return value is optional (but if data is returned, it must not be false).
     *
     * @param token The token targeted by the call.
     * @param spender The spender of the tokens
     * @param value The amount of token to transfer
     * @param bubble Behavior switch if the transfer call reverts: bubble the revert reason or return a false boolean.
     */
    function _safeApprove(IERC20 token, address spender, uint256 value, bool bubble) private returns (bool success) {
        bytes4 selector = IERC20.approve.selector;

        assembly ("memory-safe") {
            let fmp := mload(0x40)
            mstore(0x00, selector)
            mstore(0x04, and(spender, shr(96, not(0))))
            mstore(0x24, value)
            success := call(gas(), token, 0, 0x00, 0x44, 0x00, 0x20)
            // if call success and return is true, all is good.
            // otherwise (not success or return is not true), we need to perform further checks
            if iszero(and(success, eq(mload(0x00), 1))) {
                // if the call was a failure and bubble is enabled, bubble the error
                if and(iszero(success), bubble) {
                    returndatacopy(fmp, 0x00, returndatasize())
                    revert(fmp, returndatasize())
                }
                // if the return value is not true, then the call is only successful if:
                // - the token address has code
                // - the returndata is empty
                success := and(success, and(iszero(returndatasize()), gt(extcodesize(token), 0)))
            }
            mstore(0x40, fmp)
        }
    }
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/utils/ReentrancyGuard.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.5.0) (utils/ReentrancyGuard.sol)

pragma solidity ^0.8.20;

import {StorageSlot} from "./StorageSlot.sol";

/**
 * @dev Contract module that helps prevent reentrant calls to a function.
 *
 * Inheriting from `ReentrancyGuard` will make the {nonReentrant} modifier
 * available, which can be applied to functions to make sure there are no nested
 * (reentrant) calls to them.
 *
 * Note that because there is a single `nonReentrant` guard, functions marked as
 * `nonReentrant` may not call one another. This can be worked around by making
 * those functions `private`, and then adding `external` `nonReentrant` entry
 * points to them.
 *
 * TIP: If EIP-1153 (transient storage) is available on the chain you're deploying at,
 * consider using {ReentrancyGuardTransient} instead.
 *
 * TIP: If you would like to learn more about reentrancy and alternative ways
 * to protect against it, check out our blog post
 * https://blog.openzeppelin.com/reentrancy-after-istanbul/[Reentrancy After Istanbul].
 *
 * IMPORTANT: Deprecated. This storage-based reentrancy guard will be removed and replaced
 * by the {ReentrancyGuardTransient} variant in v6.0.
 *
 * @custom:stateless
 */
abstract contract ReentrancyGuard {
    using StorageSlot for bytes32;

    // keccak256(abi.encode(uint256(keccak256("openzeppelin.storage.ReentrancyGuard")) - 1)) & ~bytes32(uint256(0xff))
    bytes32 private constant REENTRANCY_GUARD_STORAGE =
        0x9b779b17422d0df92223018b32b4d1fa46e071723d6817e2486d003becc55f00;

    // Booleans are more expensive than uint256 or any type that takes up a full
    // word because each write operation emits an extra SLOAD to first read the
    // slot's contents, replace the bits taken up by the boolean, and then write
    // back. This is the compiler's defense against contract upgrades and
    // pointer aliasing, and it cannot be disabled.

    // The values being non-zero value makes deployment a bit more expensive,
    // but in exchange the refund on every call to nonReentrant will be lower in
    // amount. Since refunds are capped to a percentage of the total
    // transaction's gas, it is best to keep them low in cases like this one, to
    // increase the likelihood of the full refund coming into effect.
    uint256 private constant NOT_ENTERED = 1;
    uint256 private constant ENTERED = 2;

    /**
     * @dev Unauthorized reentrant call.
     */
    error ReentrancyGuardReentrantCall();

    constructor() {
        _reentrancyGuardStorageSlot().getUint256Slot().value = NOT_ENTERED;
    }

    /**
     * @dev Prevents a contract from calling itself, directly or indirectly.
     * Calling a `nonReentrant` function from another `nonReentrant`
     * function is not supported. It is possible to prevent this from happening
     * by making the `nonReentrant` function external, and making it call a
     * `private` function that does the actual work.
     */
    modifier nonReentrant() {
        _nonReentrantBefore();
        _;
        _nonReentrantAfter();
    }

    /**
     * @dev A `view` only version of {nonReentrant}. Use to block view functions
     * from being called, preventing reading from inconsistent contract state.
     *
     * CAUTION: This is a "view" modifier and does not change the reentrancy
     * status. Use it only on view functions. For payable or non-payable functions,
     * use the standard {nonReentrant} modifier instead.
     */
    modifier nonReentrantView() {
        _nonReentrantBeforeView();
        _;
    }

    function _nonReentrantBeforeView() private view {
        if (_reentrancyGuardEntered()) {
            revert ReentrancyGuardReentrantCall();
        }
    }

    function _nonReentrantBefore() private {
        // On the first call to nonReentrant, _status will be NOT_ENTERED
        _nonReentrantBeforeView();

        // Any calls to nonReentrant after this point will fail
        _reentrancyGuardStorageSlot().getUint256Slot().value = ENTERED;
    }

    function _nonReentrantAfter() private {
        // By storing the original value once again, a refund is triggered (see
        // https://eips.ethereum.org/EIPS/eip-2200)
        _reentrancyGuardStorageSlot().getUint256Slot().value = NOT_ENTERED;
    }

    /**
     * @dev Returns true if the reentrancy guard is currently set to "entered", which indicates there is a
     * `nonReentrant` function in the call stack.
     */
    function _reentrancyGuardEntered() internal view returns (bool) {
        return _reentrancyGuardStorageSlot().getUint256Slot().value == ENTERED;
    }

    function _reentrancyGuardStorageSlot() internal pure virtual returns (bytes32) {
        return REENTRANCY_GUARD_STORAGE;
    }
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/utils/Pausable.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.3.0) (utils/Pausable.sol)

pragma solidity ^0.8.20;

import {Context} from "../utils/Context.sol";

/**
 * @dev Contract module which allows children to implement an emergency stop
 * mechanism that can be triggered by an authorized account.
 *
 * This module is used through inheritance. It will make available the
 * modifiers `whenNotPaused` and `whenPaused`, which can be applied to
 * the functions of your contract. Note that they will not be pausable by
 * simply including this module, only once the modifiers are put in place.
 */
abstract contract Pausable is Context {
    bool private _paused;

    /**
     * @dev Emitted when the pause is triggered by `account`.
     */
    event Paused(address account);

    /**
     * @dev Emitted when the pause is lifted by `account`.
     */
    event Unpaused(address account);

    /**
     * @dev The operation failed because the contract is paused.
     */
    error EnforcedPause();

    /**
     * @dev The operation failed because the contract is not paused.
     */
    error ExpectedPause();

    /**
     * @dev Modifier to make a function callable only when the contract is not paused.
     *
     * Requirements:
     *
     * - The contract must not be paused.
     */
    modifier whenNotPaused() {
        _requireNotPaused();
        _;
    }

    /**
     * @dev Modifier to make a function callable only when the contract is paused.
     *
     * Requirements:
     *
     * - The contract must be paused.
     */
    modifier whenPaused() {
        _requirePaused();
        _;
    }

    /**
     * @dev Returns true if the contract is paused, and false otherwise.
     */
    function paused() public view virtual returns (bool) {
        return _paused;
    }

    /**
     * @dev Throws if the contract is paused.
     */
    function _requireNotPaused() internal view virtual {
        if (paused()) {
            revert EnforcedPause();
        }
    }

    /**
     * @dev Throws if the contract is not paused.
     */
    function _requirePaused() internal view virtual {
        if (!paused()) {
            revert ExpectedPause();
        }
    }

    /**
     * @dev Triggers stopped state.
     *
     * Requirements:
     *
     * - The contract must not be paused.
     */
    function _pause() internal virtual whenNotPaused {
        _paused = true;
        emit Paused(_msgSender());
    }

    /**
     * @dev Returns to normal state.
     *
     * Requirements:
     *
     * - The contract must be paused.
     */
    function _unpause() internal virtual whenPaused {
        _paused = false;
        emit Unpaused(_msgSender());
    }
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/utils/cryptography/ECDSA.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.6.0) (utils/cryptography/ECDSA.sol)

pragma solidity ^0.8.20;

/**
 * @dev Elliptic Curve Digital Signature Algorithm (ECDSA) operations.
 *
 * These functions can be used to verify that a message was signed by the holder
 * of the private keys of a given address.
 */
library ECDSA {
    enum RecoverError {
        NoError,
        InvalidSignature,
        InvalidSignatureLength,
        InvalidSignatureS
    }

    /**
     * @dev The signature is invalid.
     */
    error ECDSAInvalidSignature();

    /**
     * @dev The signature has an invalid length.
     */
    error ECDSAInvalidSignatureLength(uint256 length);

    /**
     * @dev The signature has an S value that is in the upper half order.
     */
    error ECDSAInvalidSignatureS(bytes32 s);

    /**
     * @dev Returns the address that signed a hashed message (`hash`) with `signature` or an error. This will not
     * return address(0) without also returning an error description. Errors are documented using an enum (error type)
     * and a bytes32 providing additional information about the error.
     *
     * If no error is returned, then the address can be used for verification purposes.
     *
     * The `ecrecover` EVM precompile allows for malleable (non-unique) signatures:
     * this function rejects them by requiring the `s` value to be in the lower
     * half order, and the `v` value to be either 27 or 28.
     *
     * NOTE: This function only supports 65-byte signatures. ERC-2098 short signatures are rejected. This restriction
     * is DEPRECATED and will be removed in v6.0. Developers SHOULD NOT use signatures as unique identifiers; use hash
     * invalidation or nonces for replay protection.
     *
     * IMPORTANT: `hash` _must_ be the result of a hash operation for the
     * verification to be secure: it is possible to craft signatures that
     * recover to arbitrary addresses for non-hashed data. A safe way to ensure
     * this is by receiving a hash of the original message (which may otherwise
     * be too long), and then calling {MessageHashUtils-toEthSignedMessageHash} on it.
     *
     * Documentation for signature generation:
     *
     * - with https://web3js.readthedocs.io/en/v1.3.4/web3-eth-accounts.html#sign[Web3.js]
     * - with https://docs.ethers.io/v5/api/signer/#Signer-signMessage[ethers]
     */
    function tryRecover(
        bytes32 hash,
        bytes memory signature
    ) internal pure returns (address recovered, RecoverError err, bytes32 errArg) {
        if (signature.length == 65) {
            bytes32 r;
            bytes32 s;
            uint8 v;
            // ecrecover takes the signature parameters, and the only way to get them
            // currently is to use assembly.
            assembly ("memory-safe") {
                r := mload(add(signature, 0x20))
                s := mload(add(signature, 0x40))
                v := byte(0, mload(add(signature, 0x60)))
            }
            return tryRecover(hash, v, r, s);
        } else {
            return (address(0), RecoverError.InvalidSignatureLength, bytes32(signature.length));
        }
    }

    /**
     * @dev Variant of {tryRecover} that takes a signature in calldata
     */
    function tryRecoverCalldata(
        bytes32 hash,
        bytes calldata signature
    ) internal pure returns (address recovered, RecoverError err, bytes32 errArg) {
        if (signature.length == 65) {
            bytes32 r;
            bytes32 s;
            uint8 v;
            // ecrecover takes the signature parameters, calldata slices would work here, but are
            // significantly more expensive (length check) than using calldataload in assembly.
            assembly ("memory-safe") {
                r := calldataload(signature.offset)
                s := calldataload(add(signature.offset, 0x20))
                v := byte(0, calldataload(add(signature.offset, 0x40)))
            }
            return tryRecover(hash, v, r, s);
        } else {
            return (address(0), RecoverError.InvalidSignatureLength, bytes32(signature.length));
        }
    }

    /**
     * @dev Returns the address that signed a hashed message (`hash`) with
     * `signature`. This address can then be used for verification purposes.
     *
     * The `ecrecover` EVM precompile allows for malleable (non-unique) signatures:
     * this function rejects them by requiring the `s` value to be in the lower
     * half order, and the `v` value to be either 27 or 28.
     *
     * NOTE: This function only supports 65-byte signatures. ERC-2098 short signatures are rejected. This restriction
     * is DEPRECATED and will be removed in v6.0. Developers SHOULD NOT use signatures as unique identifiers; use hash
     * invalidation or nonces for replay protection.
     *
     * IMPORTANT: `hash` _must_ be the result of a hash operation for the
     * verification to be secure: it is possible to craft signatures that
     * recover to arbitrary addresses for non-hashed data. A safe way to ensure
     * this is by receiving a hash of the original message (which may otherwise
     * be too long), and then calling {MessageHashUtils-toEthSignedMessageHash} on it.
     */
    function recover(bytes32 hash, bytes memory signature) internal pure returns (address) {
        (address recovered, RecoverError error, bytes32 errorArg) = tryRecover(hash, signature);
        _throwError(error, errorArg);
        return recovered;
    }

    /**
     * @dev Variant of {recover} that takes a signature in calldata
     */
    function recoverCalldata(bytes32 hash, bytes calldata signature) internal pure returns (address) {
        (address recovered, RecoverError error, bytes32 errorArg) = tryRecoverCalldata(hash, signature);
        _throwError(error, errorArg);
        return recovered;
    }

    /**
     * @dev Overload of {ECDSA-tryRecover} that receives the `r` and `vs` short-signature fields separately.
     *
     * See https://eips.ethereum.org/EIPS/eip-2098[ERC-2098 short signatures]
     */
    function tryRecover(
        bytes32 hash,
        bytes32 r,
        bytes32 vs
    ) internal pure returns (address recovered, RecoverError err, bytes32 errArg) {
        unchecked {
            bytes32 s = vs & bytes32(0x7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff);
            // We do not check for an overflow here since the shift operation results in 0 or 1.
            uint8 v = uint8((uint256(vs) >> 255) + 27);
            return tryRecover(hash, v, r, s);
        }
    }

    /**
     * @dev Overload of {ECDSA-recover} that receives the `r` and `vs` short-signature fields separately.
     */
    function recover(bytes32 hash, bytes32 r, bytes32 vs) internal pure returns (address) {
        (address recovered, RecoverError error, bytes32 errorArg) = tryRecover(hash, r, vs);
        _throwError(error, errorArg);
        return recovered;
    }

    /**
     * @dev Overload of {ECDSA-tryRecover} that receives the `v`,
     * `r` and `s` signature fields separately.
     */
    function tryRecover(
        bytes32 hash,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) internal pure returns (address recovered, RecoverError err, bytes32 errArg) {
        // EIP-2 still allows signature malleability for ecrecover(). Remove this possibility and make the signature
        // unique. Appendix F in the Ethereum Yellow paper (https://ethereum.github.io/yellowpaper/paper.pdf), defines
        // the valid range for s in (301): 0 < s < secp256k1n ÷ 2 + 1, and for v in (302): v ∈ {27, 28}. Most
        // signatures from current libraries generate a unique signature with an s-value in the lower half order.
        //
        // If your library generates malleable signatures, such as s-values in the upper range, calculate a new s-value
        // with 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141 - s1 and flip v from 27 to 28 or
        // vice versa. If your library also generates signatures with 0/1 for v instead 27/28, add 27 to v to accept
        // these malleable signatures as well.
        if (uint256(s) > 0x7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF5D576E7357A4501DDFE92F46681B20A0) {
            return (address(0), RecoverError.InvalidSignatureS, s);
        }

        // If the signature is valid (and not malleable), return the signer address
        address signer = ecrecover(hash, v, r, s);
        if (signer == address(0)) {
            return (address(0), RecoverError.InvalidSignature, bytes32(0));
        }

        return (signer, RecoverError.NoError, bytes32(0));
    }

    /**
     * @dev Overload of {ECDSA-recover} that receives the `v`,
     * `r` and `s` signature fields separately.
     */
    function recover(bytes32 hash, uint8 v, bytes32 r, bytes32 s) internal pure returns (address) {
        (address recovered, RecoverError error, bytes32 errorArg) = tryRecover(hash, v, r, s);
        _throwError(error, errorArg);
        return recovered;
    }

    /**
     * @dev Parse a signature into its `v`, `r` and `s` components. Supports 65-byte and 64-byte (ERC-2098)
     * formats. Returns (0,0,0) for invalid signatures.
     *
     * For 64-byte signatures, `v` is automatically normalized to 27 or 28.
     * For 65-byte signatures, `v` is returned as-is and MUST already be 27 or 28 for use with ecrecover.
     *
     * Consider validating the result before use, or use {tryRecover}/{recover} which perform full validation.
     */
    function parse(bytes memory signature) internal pure returns (uint8 v, bytes32 r, bytes32 s) {
        assembly ("memory-safe") {
            // Check the signature length
            switch mload(signature)
            // - case 65: r,s,v signature (standard)
            case 65 {
                r := mload(add(signature, 0x20))
                s := mload(add(signature, 0x40))
                v := byte(0, mload(add(signature, 0x60)))
            }
            // - case 64: r,vs signature (cf https://eips.ethereum.org/EIPS/eip-2098)
            case 64 {
                let vs := mload(add(signature, 0x40))
                r := mload(add(signature, 0x20))
                s := and(vs, shr(1, not(0)))
                v := add(shr(255, vs), 27)
            }
            default {
                r := 0
                s := 0
                v := 0
            }
        }
    }

    /**
     * @dev Variant of {parse} that takes a signature in calldata
     */
    function parseCalldata(bytes calldata signature) internal pure returns (uint8 v, bytes32 r, bytes32 s) {
        assembly ("memory-safe") {
            // Check the signature length
            switch signature.length
            // - case 65: r,s,v signature (standard)
            case 65 {
                r := calldataload(signature.offset)
                s := calldataload(add(signature.offset, 0x20))
                v := byte(0, calldataload(add(signature.offset, 0x40)))
            }
            // - case 64: r,vs signature (cf https://eips.ethereum.org/EIPS/eip-2098)
            case 64 {
                let vs := calldataload(add(signature.offset, 0x20))
                r := calldataload(signature.offset)
                s := and(vs, shr(1, not(0)))
                v := add(shr(255, vs), 27)
            }
            default {
                r := 0
                s := 0
                v := 0
            }
        }
    }

    /**
     * @dev Optionally reverts with the corresponding custom error according to the `error` argument provided.
     */
    function _throwError(RecoverError error, bytes32 errorArg) private pure {
        if (error == RecoverError.NoError) {
            return; // no error: do nothing
        } else if (error == RecoverError.InvalidSignature) {
            revert ECDSAInvalidSignature();
        } else if (error == RecoverError.InvalidSignatureLength) {
            revert ECDSAInvalidSignatureLength(uint256(errorArg));
        } else if (error == RecoverError.InvalidSignatureS) {
            revert ECDSAInvalidSignatureS(errorArg);
        }
    }
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/utils/cryptography/MessageHashUtils.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.6.0) (utils/cryptography/MessageHashUtils.sol)

pragma solidity ^0.8.24;

import {Strings} from "../Strings.sol";

/**
 * @dev Signature message hash utilities for producing digests to be consumed by {ECDSA} recovery or signing.
 *
 * The library provides methods for generating a hash of a message that conforms to the
 * https://eips.ethereum.org/EIPS/eip-191[ERC-191] and https://eips.ethereum.org/EIPS/eip-712[EIP 712]
 * specifications.
 */
library MessageHashUtils {
    error ERC5267ExtensionsNotSupported();

    /**
     * @dev Returns the keccak256 digest of an ERC-191 signed data with version
     * `0x45` (`personal_sign` messages).
     *
     * The digest is calculated by prefixing a bytes32 `messageHash` with
     * `"\x19Ethereum Signed Message:\n32"` and hashing the result. It corresponds with the
     * hash signed when using the https://ethereum.org/en/developers/docs/apis/json-rpc/#eth_sign[`eth_sign`] JSON-RPC method.
     *
     * NOTE: The `messageHash` parameter is intended to be the result of hashing a raw message with
     * keccak256, although any bytes32 value can be safely used because the final digest will
     * be re-hashed.
     *
     * See {ECDSA-recover}.
     */
    function toEthSignedMessageHash(bytes32 messageHash) internal pure returns (bytes32 digest) {
        assembly ("memory-safe") {
            mstore(0x00, "\x19Ethereum Signed Message:\n32") // 32 is the bytes-length of messageHash
            mstore(0x1c, messageHash) // 0x1c (28) is the length of the prefix
            digest := keccak256(0x00, 0x3c) // 0x3c is the length of the prefix (0x1c) + messageHash (0x20)
        }
    }

    /**
     * @dev Returns the keccak256 digest of an ERC-191 signed data with version
     * `0x45` (`personal_sign` messages).
     *
     * The digest is calculated by prefixing an arbitrary `message` with
     * `"\x19Ethereum Signed Message:\n" + len(message)` and hashing the result. It corresponds with the
     * hash signed when using the https://ethereum.org/en/developers/docs/apis/json-rpc/#eth_sign[`eth_sign`] JSON-RPC method.
     *
     * See {ECDSA-recover}.
     */
    function toEthSignedMessageHash(bytes memory message) internal pure returns (bytes32) {
        return
            keccak256(bytes.concat("\x19Ethereum Signed Message:\n", bytes(Strings.toString(message.length)), message));
    }

    /**
     * @dev Returns the keccak256 digest of an ERC-191 signed data with version
     * `0x00` (data with intended validator).
     *
     * The digest is calculated by prefixing an arbitrary `data` with `"\x19\x00"` and the intended
     * `validator` address. Then hashing the result.
     *
     * See {ECDSA-recover}.
     */
    function toDataWithIntendedValidatorHash(address validator, bytes memory data) internal pure returns (bytes32) {
        return keccak256(abi.encodePacked(hex"19_00", validator, data));
    }

    /**
     * @dev Variant of {toDataWithIntendedValidatorHash-address-bytes} optimized for cases where `data` is a bytes32.
     */
    function toDataWithIntendedValidatorHash(
        address validator,
        bytes32 messageHash
    ) internal pure returns (bytes32 digest) {
        assembly ("memory-safe") {
            mstore(0x00, hex"19_00")
            mstore(0x02, shl(96, validator))
            mstore(0x16, messageHash)
            digest := keccak256(0x00, 0x36)
        }
    }

    /**
     * @dev Returns the keccak256 digest of an EIP-712 typed data (ERC-191 version `0x01`).
     *
     * The digest is calculated from a `domainSeparator` and a `structHash`, by prefixing them with
     * `\x19\x01` and hashing the result. It corresponds to the hash signed by the
     * https://eips.ethereum.org/EIPS/eip-712[`eth_signTypedData`] JSON-RPC method as part of EIP-712.
     *
     * See {ECDSA-recover}.
     */
    function toTypedDataHash(bytes32 domainSeparator, bytes32 structHash) internal pure returns (bytes32 digest) {
        assembly ("memory-safe") {
            let ptr := mload(0x40)
            mstore(ptr, hex"19_01")
            mstore(add(ptr, 0x02), domainSeparator)
            mstore(add(ptr, 0x22), structHash)
            digest := keccak256(ptr, 0x42)
        }
    }

    /**
     * @dev Returns the EIP-712 domain separator constructed from an `eip712Domain`. See {IERC5267-eip712Domain}
     *
     * This function dynamically constructs the domain separator based on which fields are present in the
     * `fields` parameter. It contains flags that indicate which domain fields are present:
     *
     * * Bit 0 (0x01): name
     * * Bit 1 (0x02): version
     * * Bit 2 (0x04): chainId
     * * Bit 3 (0x08): verifyingContract
     * * Bit 4 (0x10): salt
     *
     * Arguments that correspond to fields which are not present in `fields` are ignored. For example, if `fields` is
     * `0x0f` (`0b01111`), then the `salt` parameter is ignored.
     */
    function toDomainSeparator(
        bytes1 fields,
        string memory name,
        string memory version,
        uint256 chainId,
        address verifyingContract,
        bytes32 salt
    ) internal pure returns (bytes32 hash) {
        return
            toDomainSeparator(
                fields,
                keccak256(bytes(name)),
                keccak256(bytes(version)),
                chainId,
                verifyingContract,
                salt
            );
    }

    /// @dev Variant of {toDomainSeparator-bytes1-string-string-uint256-address-bytes32} that uses hashed name and version.
    function toDomainSeparator(
        bytes1 fields,
        bytes32 nameHash,
        bytes32 versionHash,
        uint256 chainId,
        address verifyingContract,
        bytes32 salt
    ) internal pure returns (bytes32 hash) {
        bytes32 domainTypeHash = toDomainTypeHash(fields);

        assembly ("memory-safe") {
            // align fields to the right for easy processing
            fields := shr(248, fields)

            // FMP used as scratch space
            let fmp := mload(0x40)
            mstore(fmp, domainTypeHash)

            let ptr := add(fmp, 0x20)
            if and(fields, 0x01) {
                mstore(ptr, nameHash)
                ptr := add(ptr, 0x20)
            }
            if and(fields, 0x02) {
                mstore(ptr, versionHash)
                ptr := add(ptr, 0x20)
            }
            if and(fields, 0x04) {
                mstore(ptr, chainId)
                ptr := add(ptr, 0x20)
            }
            if and(fields, 0x08) {
                mstore(ptr, verifyingContract)
                ptr := add(ptr, 0x20)
            }
            if and(fields, 0x10) {
                mstore(ptr, salt)
                ptr := add(ptr, 0x20)
            }

            hash := keccak256(fmp, sub(ptr, fmp))
        }
    }

    /// @dev Builds an EIP-712 domain type hash depending on the `fields` provided, following https://eips.ethereum.org/EIPS/eip-5267[ERC-5267]
    function toDomainTypeHash(bytes1 fields) internal pure returns (bytes32 hash) {
        if (fields & 0x20 == 0x20) revert ERC5267ExtensionsNotSupported();

        assembly ("memory-safe") {
            // align fields to the right for easy processing
            fields := shr(248, fields)

            // FMP used as scratch space
            let fmp := mload(0x40)
            mstore(fmp, "EIP712Domain(")

            let ptr := add(fmp, 0x0d)
            // name field
            if and(fields, 0x01) {
                mstore(ptr, "string name,")
                ptr := add(ptr, 0x0c)
            }
            // version field
            if and(fields, 0x02) {
                mstore(ptr, "string version,")
                ptr := add(ptr, 0x0f)
            }
            // chainId field
            if and(fields, 0x04) {
                mstore(ptr, "uint256 chainId,")
                ptr := add(ptr, 0x10)
            }
            // verifyingContract field
            if and(fields, 0x08) {
                mstore(ptr, "address verifyingContract,")
                ptr := add(ptr, 0x1a)
            }
            // salt field
            if and(fields, 0x10) {
                mstore(ptr, "bytes32 salt,")
                ptr := add(ptr, 0x0d)
            }
            // if any field is enabled, remove the trailing comma
            ptr := sub(ptr, iszero(iszero(and(fields, 0x1f))))
            // add the closing brace
            mstore8(ptr, 0x29) // add closing brace
            ptr := add(ptr, 1)

            hash := keccak256(fmp, sub(ptr, fmp))
        }
    }
}



// ============================================================
// FILE: src/interfaces/IPortfolioExecutor.sol
// ============================================================
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.34;

/// @title IPortfolioExecutor
/// @notice Interface for the per-user portfolio executor proxy.
///
/// ## Architecture
///
/// Each user deploys their own PortfolioExecutor via the factory (EIP-1167 minimal proxy).
/// The executor validates calldata using the factory (which holds the immutable whitelist)
/// and executes DeFi operations on behalf of the user's wallet.
///
/// ## Session key types
///
/// TWO types of session keys with different permission profiles:
///
///   ONE_TIME   — each capability bit in `allowedFunctions` can be consumed
///                at most once (DEC-038). Used for buy/sell/offramp flows
///                that may span multiple capabilities (e.g., swap + bridge).
///                Runners can call `isSessionKeyValidForBit(key, bit)` before
///                submitting to avoid on-chain reverts on burnt bits.
///   PERSISTENT — long-lived key for automation (auto-rebalance, recurring buys).
///                Has daily limits, cooldown between operations, and expiration.
///
/// ## Token limits
///
/// Per-token spending limits are configured per session key. Each (sessionKey, token) pair
/// has its own TokenLimit with maxPerTx, maxDaily, and maxAllowance. This handles the
/// fundamental problem that different tokens have different decimals and values.
///
/// ## Transfer recipients
///
/// Each session key carries a single `allowedTransferRecipient` address. When the key calls
/// an ERC-20 `transfer(recipient, amount)`, the executor checks that `recipient` matches
/// exactly. There is no global factory whitelist and no per-executor list of recipients —
/// the permission lives entirely on the session key, next to its function bitmap and
/// token limits. address(0) means the key cannot transfer at all, even if bit 3 is set.
///
/// ## Central security invariant
///
///   Tokens can never leave to any address other than the user's wallet,
///   except to whitelisted protocol contracts where the user is the final beneficiary.
interface IPortfolioExecutor {

    // ──────────────────────────────────────────────────────────────────────────
    // Enums
    // ──────────────────────────────────────────────────────────────────────────

    enum KeyType {
        ONE_TIME,
        PERSISTENT
    }

    // ──────────────────────────────────────────────────────────────────────────
    // Structs
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice Per-token spending limits for a session key.
    ///
    /// @param maxPerTx     Maximum amount per single transaction. 0 = no limit.
    /// @param maxDaily     Maximum aggregate amount per day. 0 = no limit.
    /// @param dailySpent   Running total for current day (reset when day changes).
    /// @param lastResetDay The day number (block.timestamp / 86400) of the last daily reset.
    /// @param maxAllowance Lifetime maximum spend for this (key, token) pair. 0 = no limit.
    ///                     Similar to Alchemy's erc20SpendLimit.
    /// @param totalSpent   Running lifetime total spent.
    struct TokenLimit {
        uint256 maxPerTx;
        uint256 maxDaily;
        uint256 dailySpent;
        uint256 lastResetDay;
        uint256 maxAllowance;
        uint256 totalSpent;
    }

    /// @notice Parameters for setting a token limit (subset of TokenLimit — no running totals).
    struct TokenLimitParams {
        uint256 maxPerTx;
        uint256 maxDaily;
        uint256 maxAllowance;
    }

    /// @notice Configuration for an authorized session key.
    ///
    /// @param keyType                  ONE_TIME or PERSISTENT
    /// @param allowedFunctions         Bitmap of allowed capabilities on this executor.
    ///                                 DEC-030: the executor derives the required bit
    ///                                 from `(protocolType, selector)` on every call and
    ///                                 reverts `FunctionNotAllowed` when the derived bit
    ///                                 is not set. Defined bits:
    ///                                   bit 0 — swap   (Uniswap UR execute, approveOrder, cancelOrder)
    ///                                   bit 1 — bridge (LayerZero OFT `send`, CCTP `depositForBurn`)
    ///                                   bit 2 — stake  (Aave supply/withdraw, Curve exchange, BRLA stake/unstake)
    ///                                   bit 3 — transfer (ERC-20 `transfer`)
    ///                                   bit 4 — approve  (ERC-20 `approve`, Permit2 `approve`)
    ///                                 Bits 5-255 are reserved for future capabilities.
    ///                                 For `GENERIC_PARAM` targets the expected bit is
    ///                                 read from `SelectorConfig.functionBit` on the factory.
    /// @param cooldown                 Minimum seconds between executions (PERSISTENT only). 0 = no cooldown.
    /// @param lastExecution            Timestamp of last execution.
    /// @param expiresAt                Unix timestamp when the key becomes unusable. 0 = never (not recommended).
    /// @param allowedTransferRecipient Single address this session key is allowed to ERC-20 `transfer` to.
    ///                                 address(0) = this key cannot perform any transfer (even if bit 3 is set).
    ///                                 Scope: checked only for `SEL_ERC20_TRANSFER`. Swap/bridge/stake
    ///                                 targets are still validated against the factory whitelist.
    /// @param _reservedUnused          DEC-038: MANDATORY storage gap at slot 5 byte 20 (the byte that
    ///                                 previously held `bool used`). Preserves `revoked` at byte 21 so
    ///                                 pre-existing on-chain values decode correctly post-upgrade.
    ///                                 DO NOT remove — the storage baseline test will catch any drift.
    /// @param revoked                  Whether the key has been explicitly revoked by the owner.
    /// @param usedFunctions            DEC-038: bitmap of capability bits already consumed by this
    ///                                 ONE_TIME key. Each bit in `allowedFunctions` is burned
    ///                                 independently on first use. Always 0 for PERSISTENT keys.
    struct SessionConfig {
        KeyType keyType;
        uint256 allowedFunctions;
        uint256 cooldown;
        uint256 lastExecution;
        uint256 expiresAt;
        address allowedTransferRecipient;
        uint8 _reservedUnused;
        bool revoked;
        uint256 usedFunctions;
    }

    /// @notice Parameters for adding a new session key (subset of SessionConfig).
    struct SessionParams {
        KeyType keyType;
        uint256 allowedFunctions;
        uint256 cooldown;
        uint256 expiresAt;
        address allowedTransferRecipient;
    }

    /// @notice Convenience struct for adding a session key with initial token limits.
    struct TokenLimitEntry {
        address token;
        TokenLimitParams limits;
    }

    /// @notice 1inch Limit Order Protocol v4 Order struct (DEC-025).
    ///
    ///         Layout matches 1inch LOP v4 exactly so the EIP-712 hash recomputed
    ///         by `approveOrder` is identical to the hash 1inch computes at fill time.
    ///
    /// @dev `makerTraits` is a packed `uint256` of flags (see 1inch LOP v4). The
    ///      executor rejects orders whose traits include PRE_INTERACTION_CALL_FLAG,
    ///      POST_INTERACTION_CALL_FLAG, or HAS_EXTENSION_FLAG; requires USE_PERMIT2_FLAG.
    ///
    ///      DEC-025 gatekeeps this struct:
    ///        - `maker` must equal `address(this)` (the executor).
    ///        - `receiver` must equal `_owner` (the user's wallet).
    ///        - `verifyingContract` (the 1inch LOP v4 address that will validate the fill)
    ///          is passed separately to `approveOrder` and must be present in the
    ///          factory's `_signingContracts` whitelist with a non-zero domain separator.
    struct Order {
        uint256 salt;
        address maker;
        address receiver;
        address makerAsset;
        address takerAsset;
        uint256 makingAmount;
        uint256 takingAmount;
        uint256 makerTraits;
    }

    // ──────────────────────────────────────────────────────────────────────────
    // Events
    // ──────────────────────────────────────────────────────────────────────────

    event SessionKeyAdded(address indexed key, KeyType keyType, uint256 expiresAt);
    event SessionKeyRevoked(address indexed key);
    event SessionKeyDeleted(address indexed key);

    /// @notice Emitted when a ONE_TIME key consumes one or more capability bits.
    /// @param key Address of the session key.
    /// @param bitsConsumed Bitmask of bits consumed in this call/batch.
    event SessionKeyUsed(address indexed key, uint256 bitsConsumed);

    event TokenLimitSet(address indexed sessionKey, address indexed token, uint256 maxPerTx, uint256 maxDaily, uint256 maxAllowance);
    event TokenLimitRemoved(address indexed sessionKey, address indexed token);

    event ExecutionPerformed(
        address indexed sessionKey,
        address indexed target,
        bytes4 selector,
        uint256 value
    );

    event TokensRescued(address indexed token, address indexed to, uint256 amount);
    event NativeRescued(address indexed to, uint256 amount);

    /// @notice Emitted when a session key pre-approves a 1inch order (DEC-025).
    /// @param approver        The session key that approved the order.
    /// @param orderHash       EIP-712 hash of the Order struct (matches what 1inch computes).
    /// @param verifyingContract 1inch LOP address whose domain separator was used.
    /// @param makerAsset      Token the executor will release via Permit2 on fill.
    /// @param makingAmount    Amount approved (pulled from owner into executor).
    /// @param deadline        Unix timestamp after which Permit2 approval expires.
    event OrderApproved(
        address indexed approver,
        bytes32 indexed orderHash,
        address indexed verifyingContract,
        address makerAsset,
        uint256 makingAmount,
        uint256 deadline
    );

    /// @notice Emitted when a previously-approved order is cancelled (DEC-025).
    ///         Carries `makerAsset` + `verifyingContract` so off-chain indexers
    ///         can match the cancel back to the original approval without holding
    ///         state locally.
    event OrderCancelled(
        address indexed canceller,
        bytes32 indexed orderHash,
        address makerAsset,
        address verifyingContract
    );

    // ──────────────────────────────────────────────────────────────────────────
    // Errors
    // ──────────────────────────────────────────────────────────────────────────

    error SessionKeyNotRegistered(address key);
    error SessionKeyRevoked_(address key);
    error SessionKeyExpired(address key);
    /// @dev DEC-038: the `bit` parameter is the capability bit *index* (0-4 today;
    ///      see `allowedFunctions` for the canonical mapping) that was already
    ///      consumed on this ONE_TIME key — NOT a bitmask. The contract checks
    ///      `usedFunctions & (1 << bit)` internally.
    error SessionKeyAlreadyUsed(address key, uint256 bit);
    error SessionKeyAlreadyRegistered(address key);
    error InvalidExpiresAt();
    error CooldownNotElapsed(address key, uint256 nextAllowed);
    error PerTxLimitExceeded(address token, uint256 amount, uint256 max);
    error DailyLimitExceeded(address token, uint256 spent, uint256 max);
    error AllowanceLimitExceeded(address token, uint256 totalSpent, uint256 max);
    error TokenNotAllowedForKey(address key, address token);
    error TokenLimitNotConfigured(address key, address token);
    error DuplicateTokenInEntries(address token);
    error TransferAmountExceedsSpendAmount(uint256 transferAmount, uint256 spendAmount);
    error FunctionNotAllowed(address key, uint256 functionBit);
    error TransferRecipientNotAllowedForKey(address key, address recipient);
    error NotOwner();
    error ExecutionFailed(address target, bytes returnData);
    error AlreadyInitialized();
    error ZeroAddress();

    // DEC-025 — pre-approved order errors
    /// @notice Thrown when `approveOrder` receives an order with `maker != executor`.
    error OrderMakerNotExecutor(address maker);
    /// @notice Thrown when `approveOrder` receives an order with `receiver != owner`.
    error ReceiverNotOwner(address receiver, address owner);
    /// @notice Thrown when the Order's `verifyingContract` is not present in the factory's signing-contracts whitelist.
    error SigningContractNotWhitelisted(address verifyingContract);
    /// @notice Thrown when `ecrecover(orderHash, sessionKeySig)` does not equal `msg.sender`.
    error InvalidSessionKeySignature(address expected, address recovered);
    /// @notice Thrown when `makerTraits` violates the v1 constraints (USE_PERMIT2 required; PRE/POST_INTERACTION and HAS_EXTENSION forbidden).
    error InvalidMakerTraits(uint256 traits);
    /// @notice Thrown when `approveOrder` is called with an already-approved orderHash.
    error OrderAlreadyApproved(bytes32 orderHash);
    /// @notice Thrown when `cancelOrder` is called on an orderHash that was never approved.
    error OrderNotApproved(bytes32 orderHash);
    /// @notice Thrown when a non-approver, non-owner caller tries to cancel an order.
    error NotAuthorizedToCancel(address caller, address approver);
    /// @notice Thrown when `approveOrder` receives a `deadline` that is not strictly
    ///         in the future (DEC-026 — rejects `deadline == 0` and past timestamps).
    error DeadlineNotInFuture(uint48 deadline, uint256 nowTs);
    /// @notice Thrown when an order's `makingAmount` would truncate when cast to
    ///         `uint160` for the Permit2 allowance (DEC-026 fix for M-1).
    error MakingAmountTooLarge(uint256 makingAmount);
    /// @notice Thrown by `approveOrder` when the accumulated Permit2 allowance
    ///         (current amount + new order's makingAmount) would overflow the
    ///         canonical `uint160` amount slot (DEC-037). Defensive — only
    ///         reachable with pathological inputs on 18-decimal tokens.
    error BalanceTooLargeForPermit2(uint256 requestedAmount);

    // ──────────────────────────────────────────────────────────────────────────
    // Initialization (called once by factory)
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice Initialize the proxy. Called once by the factory at creation time.
    /// @param owner_   The user's wallet address (becomes the owner).
    /// @param factory_ The factory address — used for BOTH pause checks AND whitelist lookups.
    function initialize(address owner_, address factory_) external;

    // ──────────────────────────────────────────────────────────────────────────
    // Session key management — onlyOwner
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice Register a new session key with the given configuration.
    function addSessionKey(address key, SessionParams calldata params) external;

    /// @notice Register a new session key with initial token limits in a single tx.
    function addSessionKeyWithLimits(
        address key,
        SessionParams calldata params,
        TokenLimitEntry[] calldata tokenLimits
    ) external;

    /// @notice Immediately revoke a session key. It can never be used again.
    function revokeSessionKey(address key) external;

    /// @notice Delete a revoked or expired session key from storage (gas refund).
    function deleteSessionKey(address key) external;

    // ──────────────────────────────────────────────────────────────────────────
    // Token limit management — onlyOwner
    //
    // Per-token spending limits for each session key. Different tokens have
    // different decimals and values, so limits must be per-token.
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice Set or update token limits for a session key.
    function setTokenLimit(address key, address token, TokenLimitParams calldata limits) external;

    /// @notice Remove a token from the session key's allowed list.
    function removeTokenLimit(address key, address token) external;

    /// @notice Get the token limit for a (key, token) pair.
    function getTokenLimit(address key, address token) external view returns (TokenLimit memory);

    // ──────────────────────────────────────────────────────────────────────────
    // Execution — onlySessionKey
    //
    // The execute function includes spendToken and spendAmount so the executor
    // can: (1) pull tokens from the user's wallet via transferFrom, (2) track
    // per-token spending limits. If spendToken is address(0), no token pull
    // and no limit tracking (for approve-only or zero-cost operations).
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice Execute a validated DeFi operation.
    ///
    /// @dev Token flow when `spendToken != address(0) && spendAmount > 0`:
    ///        1. Enforce per-token limits (per-tx, daily, allowance)
    ///        2. Pull tokens from owner via transferFrom(owner, executor, amount)
    ///        3. Approve `target` to spend `amount` of `spendToken`
    ///        4. Call `target.call{value}(data)`
    ///        5. Reset the approval to 0 (prevents leftover allowance)
    ///
    /// @dev IMPORTANT: `target` is the direct callee. If the protocol uses a
    ///      separate spender (e.g. Uniswap Universal Router pulls tokens via
    ///      Permit2 rather than itself, or 1inch uses AggregationRouter), the
    ///      runner must:
    ///        - pre-approve the real spender via a prior call through the
    ///          executor (PERMIT2 or ERC20 approve path), and
    ///        - pass `spendToken = address(0)` here to skip the redundant
    ///          approve-to-target.
    ///      Direct-pull protocols (Aave, Curve, BRLA stake, CCTP) should pass
    ///      the real spendToken/spendAmount so the executor pulls + approves
    ///      atomically.
    ///
    /// @dev DEC-030: the session key's required capability bit is derived
    ///      on-chain from `(protocolType, selector)`. The runner does NOT pass
    ///      it — doing so would only introduce a mismatch surface. The executor
    ///      reverts `FunctionNotAllowed(key, bit)` when the derived bit is not
    ///      set in `SessionConfig.allowedFunctions`.
    ///
    /// @param target       The protocol contract to call (must be in the whitelist).
    /// @param value        Native ETH to send (only for LayerZero/Uniswap).
    /// @param data         The calldata to forward (validated against whitelist rules).
    /// @param spendToken   The ERC-20 token being spent. address(0) = no token pull / no limit tracking.
    /// @param spendAmount  Amount of spendToken to pull from user and track against limits.
    function execute(
        address target,
        uint256 value,
        bytes calldata data,
        address spendToken,
        uint256 spendAmount
    ) external payable;

    /// @notice Execute a batch of validated DeFi operations atomically.
    /// @dev DEC-030: per-call capability bits are derived on-chain from each
    ///      `(protocolType, selector)`; there is no `functionBit` parameter.
    /// @param targets      The protocol contracts to call.
    /// @param values       Native ETH amounts per call.
    /// @param datas        Calldata per call.
    /// @param spendTokens  Token being spent per call. address(0) = no pull/tracking for that call.
    /// @param spendAmounts Amount per call.
    function executeBatch(
        address[] calldata targets,
        uint256[] calldata values,
        bytes[] calldata datas,
        address[] calldata spendTokens,
        uint256[] calldata spendAmounts
    ) external payable;

    // ──────────────────────────────────────────────────────────────────────────
    // Rescue — onlyOwner
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice Rescue ERC-20 tokens stuck in the executor. Always sends to owner.
    function rescueTokens(address token, uint256 amount) external;

    /// @notice Rescue native ETH stuck in the executor. Always sends to owner.
    function rescueNative(uint256 amount) external;

    // ──────────────────────────────────────────────────────────────────────────
    // DEC-025 — Pre-approved orders (1inch LOP v4 via EIP-1271)
    //
    // The session key signs a 1inch Order off-chain, then calls `approveOrder`
    // on-chain before the order is posted to the off-chain relayer (Avenia).
    // When a taker fills the order, 1inch LOP calls `isValidSignature` on the
    // executor — which returns the EIP-1271 magic value only if the order hash
    // is present in `_orderApprover` (DEC-036 dropped the caller-whitelist
    // gate so off-chain relayers can eth_call the view).
    //
    // Tokens are pulled from the owner into the executor during `approveOrder`
    // (so 1inch can pull them out via Permit2 at fill time). DEC-037: the
    // per-(makerAsset, verifyingContract) Permit2 slot is SUMMED across live
    // orders — approve INCREMENTS by makingAmount, cancel DECREMENTS by the
    // cancelled order's unfilled portion. Expiration is max of all live
    // orders' deadlines and auto-expires once the latest passes.
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice Pre-approve a 1inch Order for the executor as maker.
    ///
    /// @dev Validation performed (DEC-025):
    ///        - `order.maker == address(this)` (executor is the maker)
    ///        - `order.receiver == _owner`
    ///        - `verifyingContract` is whitelisted in the factory's signing contracts
    ///        - session key signature recovers to `msg.sender`
    ///        - `makerTraits` satisfies v1 constraints
    ///        - per-token limits enforced against `makingAmount`
    ///      Token flow: `safeTransferFrom(owner, executor, makingAmount)`, then
    ///      Permit2 allowance INCREMENT by `makingAmount` with expiration
    ///      `max(currentExpiration, deadline)` (DEC-037 — supports multiple
    ///      live orders on the same (makerAsset, verifyingContract) slot).
    ///
    /// @param order              The 1inch Order struct.
    /// @param verifyingContract  The 1inch LOP contract whose domain separator should be used for the EIP-712 hash.
    /// @param deadline           Unix timestamp matching the order's expiration — used for the Permit2 allowance window.
    /// @param sessionKeySig      ECDSA signature of the order hash by the session key.
    function approveOrder(
        Order calldata order,
        address verifyingContract,
        uint48 deadline,
        bytes calldata sessionKeySig
    ) external;

    /// @notice Cancel a previously-approved order.
    /// @dev Callable by the original approving session key or by the owner.
    ///      DEC-026: `makerAsset` and `verifyingContract` are no longer passed
    ///      by the caller — they're read back from the approval record, so the
    ///      Permit2 decrement always targets the correct (token, spender) pair
    ///      and can't be steered with mismatched parameters (fix for H-4).
    ///
    ///      DEC-037: Clears the approval record and DECREMENTS the Permit2
    ///      allowance by this order's still-unfilled portion (read from the
    ///      signing contract's `rawRemainingInvalidatorForOrder`; falls back
    ///      to the stored `makingAmount` if the selector is missing). Sibling
    ///      orders on the same slot keep their allowance share and expiration
    ///      window. Emits `OrderCancelled`. The owner can then use
    ///      `rescueTokens` to recover any still-committed maker asset.
    function cancelOrder(bytes32 orderHash) external;

    // ──────────────────────────────────────────────────────────────────────────
    // DEC-025 / DEC-026 — view helpers
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice Full metadata for an approved order.
    /// @dev Returns zeroed struct if `orderHash` has never been approved (or was
    ///      cancelled). Intended for runners / indexers that want the approval
    ///      record without scanning events.
    struct ApprovedOrderView {
        address approver;
        address makerAsset;
        address verifyingContract;
        /// @notice DEC-037: the order's `makingAmount` stored at approve-time.
        /// Runners use this to compute per-order Permit2 allowance share off-chain
        /// (via `rawRemainingInvalidatorForOrder` + this value).
        uint256 makingAmount;
    }

    /// @notice Read the approval record for a given order hash.
    function getApprovedOrder(bytes32 orderHash) external view returns (ApprovedOrderView memory);

    /// @notice EIP-1271 callback for 1inch LOP v4 to validate the executor as maker.
    /// @dev Three gates (DEC-026 + DEC-036 — caller-whitelist gate dropped):
    ///      Returns `0x1626ba7e` iff ALL hold:
    ///        (i)   the orderHash was pre-approved via `approveOrder`
    ///              (`_orderApprover[hash].approver != address(0)`),
    ///        (ii)  the factory is not paused,
    ///        (iii) the approver session key is still valid (registered, not
    ///              revoked, not expired).
    ///      Returns the `0xffffffff` invalid sentinel on any failed gate
    ///      (never reverts — some LOP paths dislike reverts inside EIP-1271).
    ///      DEC-036 dropped a 4th `msg.sender` whitelist gate so off-chain
    ///      relayers (Avenia, 1inch orderbook) can `eth_call` from arbitrary
    ///      addresses; the safety argument now rests on the per-spender
    ///      Permit2 allowance (I36.a/b — see PortfolioExecutor.sol body).
    ///      DEC-038: `usedFunctions` is intentionally NOT consulted here so
    ///      single-bit ONE_TIME approveOrder keys remain fillable post-burn
    ///      (DEC-027 preservation).
    function isValidSignature(bytes32 hash, bytes calldata signature) external view returns (bytes4);

    // ──────────────────────────────────────────────────────────────────────────
    // View functions
    // ──────────────────────────────────────────────────────────────────────────

    function owner() external view returns (address);
    function factory() external view returns (address);
    function getSessionKey(address key) external view returns (SessionConfig memory);
    function isSessionKeyValid(address key) external view returns (bool);

    /// @notice Returns true iff the given key can currently execute `bit`.
    /// @dev DEC-038: runners should call this before submitting a tx to avoid
    ///      on-chain reverts. Also returns false for unregistered, revoked, or
    ///      expired keys. For PERSISTENT keys, also evaluates cooldown.
    ///      Returns false for `bit >= 256` because `1 << 256` wraps to 0 in
    ///      Solidity 0.8, so `allowedFunctions & 0 == 0` would incorrectly read
    ///      as "bit not allowed" rather than the intended "bit out of range".
    /// @param key The session key address.
    /// @param bit The capability bit index (0 = SWAP, 1 = BRIDGE, 2 = STAKE,
    ///            3 = TRANSFER, 4 = APPROVE). See `allowedFunctions` for the
    ///            canonical bit assignment; bits 5-255 are currently reserved
    ///            and will return false.
    function isSessionKeyValidForBit(address key, uint256 bit) external view returns (bool);

    /// @notice DEC-026 — executor's own EIP-712 domain separator. Runners need
    ///         this to construct the session-key signature digest off-chain.
    function DOMAIN_SEPARATOR() external view returns (bytes32);
}



// ============================================================
// FILE: src/interfaces/IPortfolioExecutorFactory.sol
// ============================================================
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.34;

/// @title IPortfolioExecutorFactory
/// @notice Factory + whitelist: deploys per-user executor proxies AND holds
///         the immutable protocol whitelist data.
///
/// ## Merged design
///
/// This contract serves BOTH roles:
///   1. Factory — deploys EIP-1167 clones of PortfolioExecutor.
///   2. Whitelist — holds the immutable list of allowed protocols, selectors,
///      spenders, and signing contracts.
///
/// Note: ERC-20 transfer recipients are NOT stored in the factory. They live
/// per session key inside the executor — see `SessionConfig.allowedTransferRecipient`.
///
/// All whitelist data is set in the constructor and CANNOT be changed after
/// deployment. To update the whitelist, deploy a new factory and have users
/// deploy a new executor from the new factory (DEC-018: no migration).
///
/// ## Why merge?
///
/// A separate ProtocolRegistry was dropped to reduce contract count from 3 to 2.
/// In exchange, the Safe must track deployed factories off-chain and pause each
/// one individually in an emergency.
///
/// ## Guardian
///
/// A separate address that can ONLY pause all executors (emergency kill switch).
/// Cannot unpause, cannot change whitelist, cannot deploy executors.
interface IPortfolioExecutorFactory {

    // ──────────────────────────────────────────────────────────────────────────
    // Structs & enums (whitelist data types)
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice Identifies the validation logic applied to calls targeting a whitelisted contract.
    enum ProtocolType {
        /// @dev ERC-20 token contract. approve() and transfer() only.
        ERC20_TOKEN,
        /// @dev Uniswap Permit2 contract. approve(token, spender, amount, expiration) only.
        PERMIT2,
        /// @dev Uniswap Universal Router. execute(commands, inputs, deadline) only.
        UNISWAP_ROUTER,
        /// @dev LayerZero OFT contract. send(SendParam, MessagingFee, refundAddress) only.
        LAYERZERO_OFT,
        /// @dev Generic protocol with fixed-offset recipient address(es).
        GENERIC_PARAM
    }

    /// @notice Configuration for an allowed selector under a GENERIC_PARAM protocol.
    ///
    /// @param offset1      First recipient byte offset in calldata (must be `4 + 32*k`).
    /// @param offset2      Optional second recipient offset (0 = unused).
    /// @param isBytes32    Whether the recipient field is ABI-typed as `bytes32` rather
    ///                     than `address` (CCTP `mintRecipient`). Dirty high bits are
    ///                     rejected in both cases.
    /// @param enabled      Set-once flag used to distinguish an unregistered selector
    ///                     from one deliberately registered with all-zero metadata.
    /// @param functionBit  Bit index (0-255) in `SessionConfig.allowedFunctions` that
    ///                     this selector maps to (DEC-030). The executor derives the
    ///                     required capability bit from `(protocolType, selector)` and
    ///                     reads this field for `GENERIC_PARAM` targets where the
    ///                     protocol type alone is ambiguous (e.g. CCTP = bridge vs.
    ///                     Aave / Curve / BRLA = stake). Populated per-entry at
    ///                     factory construction.
    struct SelectorConfig {
        uint16 offset1;
        uint16 offset2;
        bool isBytes32;
        bool enabled;
        uint8 functionBit;
    }

    /// @notice Constructor input: a protocol address and its validation type.
    struct ProtocolEntry {
        address addr;
        ProtocolType protocolType;
    }

    /// @notice Constructor input: a (target, selector, config) tuple for GENERIC_PARAM protocols.
    struct SelectorEntry {
        address target;
        bytes4 selector;
        SelectorConfig config;
    }

    /// @notice Constructor input: a signing contract and the EIP-712 metadata
    ///         needed to reproduce the hash it will check at verify time.
    ///
    /// @param addr             The signing contract address (e.g., 1inch LOP v4 per chain).
    /// @param domainSeparator  The EIP-712 `DOMAIN_SEPARATOR()` as returned by the
    ///                         signing contract on THIS chain. Must be computed /
    ///                         fetched off-chain at factory-deploy time against the
    ///                         live contract on the target chain.
    /// @param orderTypehash    The EIP-712 type hash for the Order struct that the
    ///                         signing contract uses internally. Storing this per
    ///                         signing contract (DEC-026) lets the executor adapt
    ///                         to per-version / per-chain variations without a code
    ///                         change. A mismatch between this value and what the
    ///                         signing contract actually uses produces orphan hashes
    ///                         that cannot be filled — easy to detect at integration
    ///                         time via a fork test.
    struct SigningContractEntry {
        address addr;
        bytes32 domainSeparator;
        bytes32 orderTypehash;
    }

    /// @notice Runtime view of a signing contract's EIP-712 metadata.
    struct SigningContractConfig {
        bytes32 domainSeparator;
        bytes32 orderTypehash;
    }

    // ──────────────────────────────────────────────────────────────────────────
    // Events
    // ──────────────────────────────────────────────────────────────────────────

    event ExecutorCreated(address indexed owner, address indexed executor);
    event GuardianUpdated(address indexed oldGuardian, address indexed newGuardian);

    // ──────────────────────────────────────────────────────────────────────────
    // Errors
    // ──────────────────────────────────────────────────────────────────────────

    // Factory errors
    error ExecutorAlreadyExists(address owner);
    error NotGuardianOrOwner();
    error ZeroAddress();

    // Whitelist (constructor) errors
    error ZeroProtocolAddress();
    error SelectorTargetNotRegistered(address target);
    error TargetNotGenericParam(address target);
    error InvalidOffset(uint256 offset);
    error OffsetNotAligned(uint256 offset);
    error DuplicateOffsets(uint256 offset);
    error ZeroSpenderAddress();
    error ZeroSigningContract();
    error ZeroDomainSeparator();
    error ZeroOrderTypehash();
    error DuplicateProtocol(address addr);
    error DuplicateSelector(address target, bytes4 selector);
    error DuplicateSpender(address spender);
    error DuplicateSigningContract(address addr);
    /// @notice Thrown when a `GENERIC_PARAM` selector entry declares a
    ///         `functionBit` outside the defined capability range
    ///         {1 (bridge), 2 (stake), 3 (transfer), 4 (approve)}. Bit 0 (swap)
    ///         is reserved for `UNISWAP_ROUTER`; bits 5-255 are not allocated
    ///         today. A misconfig here would let a session key without the
    ///         intended capability bit reach a `GENERIC_PARAM` target, so the
    ///         factory rejects it at construction (DEC-030 hardening).
    error InvalidFunctionBit(uint8 functionBit);

    // ──────────────────────────────────────────────────────────────────────────
    // Factory functions
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice Deploy a new executor proxy for the caller.
    ///         The executor references THIS factory as both its pause source and whitelist.
    /// @return executor The address of the newly deployed proxy.
    function createExecutor() external returns (address executor);

    // ──────────────────────────────────────────────────────────────────────────
    // Admin — onlyOwner (Safe multisig)
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice Update the guardian address.
    function setGuardian(address newGuardian) external;

    // ──────────────────────────────────────────────────────────────────────────
    // Emergency pause
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice Pause all executor operations globally. Callable by Safe OR guardian.
    function pause() external;

    /// @notice Unpause all executor operations. Only callable by Safe owner.
    function unpause() external;

    // ──────────────────────────────────────────────────────────────────────────
    // View functions — factory
    // ──────────────────────────────────────────────────────────────────────────

    function implementation() external view returns (address);
    function guardian() external view returns (address);
    function getExecutor(address owner) external view returns (address);
    function predictExecutor(address userWallet) external view returns (address);

    // ──────────────────────────────────────────────────────────────────────────
    // View functions — whitelist
    // ──────────────────────────────────────────────────────────────────────────

    function getProtocol(address addr) external view returns (bool registered, ProtocolType pt);
    function getSelector(address target, bytes4 selector) external view returns (SelectorConfig memory);
    function isAllowedSpender(address spender) external view returns (bool);
    function getSigningContractDomainSeparator(address addr) external view returns (bytes32);
    /// @notice Full EIP-712 config for a signing contract. Returns zeroed struct
    ///         for addresses that aren't whitelisted.
    function getSigningContract(address addr) external view returns (SigningContractConfig memory);
    function openErc20Mode() external view returns (bool);

    /// @notice Canonical wrapped-native ERC-20 address for this chain (DEC-033).
    ///         WETH on Ethereum / Base / Base Sepolia; WPOL on Polygon.
    ///         Pinned at factory deploy time so `UniswapCommandParser` can
    ///         verify that the `swap → unwrap-native` 2-command pattern actually
    ///         outputs the chain's wrapped-native token (and not some other
    ///         token that an attacker would leave as residue on the router).
    function wrappedNative() external view returns (address);

    // ──────────────────────────────────────────────────────────────────────────
    // View functions — enumerable (auditing)
    // ──────────────────────────────────────────────────────────────────────────

    function getAllProtocols() external view returns (address[] memory addrs, ProtocolType[] memory types);
    function getAllAllowedSpenders() external view returns (address[] memory);
    function getAllSigningContracts() external view returns (address[] memory);
}



// ============================================================
// FILE: src/libraries/UniswapCommandParser.sol
// ============================================================
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.34;

/// @title UniswapCommandParser
/// @notice Validates that every recipient embedded in Uniswap Universal Router calldata
///         routes funds back to the user's wallet by the end of the command sequence.
///
/// ## Why this exists
///
/// The Uniswap Universal Router accepts two parallel arrays:
///   - `bytes commands` — each byte is a command ID (e.g. V3_SWAP_EXACT_IN = 0x00)
///   - `bytes[] inputs`  — ABI-encoded parameters for each command
///
/// A compromised runner could embed `recipient = attacker` anywhere inside these arrays.
/// This library decodes every command that carries a recipient field and reverts if
/// any of them could cause output tokens to land outside the wallet.
///
/// ## Universal Router command byte layout (DEC-034)
///
/// The command byte is structured as:
///   bit 7     — `FLAG_ALLOW_REVERT` (ignored when classifying commands)
///   bit 6     — reserved (unused today; masked off by `COMMAND_TYPE_MASK`)
///   bits 5-0  — command type (values 0x00–0x3F; canonical UR enumerates through 0x40)
///
/// We mask with `COMMAND_TYPE_MASK = 0x7F` (matches Uniswap's canonical
/// `Commands.COMMAND_TYPE_MASK`). Pre-DEC-034 the mask was `0x1F`, which
/// aliased `0x21 (EXECUTE_SUB_PLAN)` into V3_SWAP_EXACT_OUT and
/// `0x40 (ACROSS_V4_DEPOSIT_V3)` into V3_SWAP_EXACT_IN — both now correctly
/// reach the `UnknownCommand` default branch.
///
/// ## Recipient conventions used by the router (DEC-029 → DEC-032)
///
/// Every command that carries a recipient field must resolve that recipient to the user's
/// wallet. Both sentinel values are rejected in the executor model:
///
///   MSG_SENDER   = address(1)  — resolves to the **executor** (the router's caller),
///                                NOT the wallet. Leaves funds stuck on the executor.
///   ADDRESS_THIS = address(2)  — resolves to the **router itself**. Any balance left on
///                                the public Universal Router can be swept by any third
///                                party in a later tx. DEC-029 originally accepted
///                                ADDRESS_THIS on intermediate V2/V3 swap hops provided a
///                                later terminal command drained the router to the wallet.
///                                A post-Wave-6 review (DEC-032) showed that flag-based
///                                sequence accounting can be bypassed when the terminal
///                                sweep targets a different token than the intermediate
///                                hop produced, so v1 tightens the rule to wallet-only.
///                                Composability via router-held intermediates is deferred
///                                to a future per-token accounting pass.
///
/// Commands with recipient fields (all wallet-only):
///   * V2/V3_SWAP_EXACT_IN/OUT: recipient at input offset 0
///   * SWEEP / PAY_PORTION: recipient at input offset 32
///   * UNWRAP_WETH: recipient at input offset 0
///   * WRAP_ETH: recipient at input offset 0  (DEC-032: previously skipped; could
///                                             wrap executor-held ETH to attacker.)
///   * PERMIT2_TRANSFER_FROM: recipient at input offset 32  (DEC-032: previously skipped;
///                                             could route executor-approved tokens out.)
///
/// Commands rejected outright:
///   * TRANSFER (ERC-20 transfer inside UR)
///   * PERMIT2_TRANSFER_FROM_BATCH (array of transfers; parsing complexity defers to v2)
///   * anything not enumerated in this library
///
/// Commands skipped (no fund flow in the executor model):
///   * PERMIT2_PERMIT / PERMIT2_PERMIT_BATCH — pure signature-based allowance grants; the
///     signer is recovered from the signature, so an attacker cannot forge an executor
///     signature to move executor-owned allowances.
///   * BALANCE_CHECK_ERC20 — pure read, no fund flow.
///
/// ## Memory vs calldata
///
/// This library operates on `memory` byte arrays. The main contract receives calldata
/// and decodes it via `abi.decode`, which produces memory. External callers (e.g. tests)
/// can pass calldata — Solidity implicitly copies to memory.
library UniswapCommandParser {
    // ──────────────────────────────────────────────────────────────────────────
    // Command type constants — lower 7 bits of the command byte (DEC-034).
    //
    // Canonical Uniswap `Commands.sol` uses `COMMAND_TYPE_MASK = 0x7f`; bit 7
    // is `FLAG_ALLOW_REVERT`. Pre-DEC-034 this library masked with `0x1F`,
    // aliasing bytes 0x20+ into the low-5-bit slots — concretely
    // `0x21 (EXECUTE_SUB_PLAN)` was aliased to `V3_SWAP_EXACT_OUT` and
    // `0x40 (ACROSS_V4_DEPOSIT_V3)` to `V3_SWAP_EXACT_IN`. The mask is now
    // aligned with the router so any byte outside the enumerated set below
    // reaches the `UnknownCommand` default branch.
    // ──────────────────────────────────────────────────────────────────────────

    uint8 internal constant V3_SWAP_EXACT_IN  = 0x00;
    uint8 internal constant V3_SWAP_EXACT_OUT = 0x01;
    uint8 internal constant PERMIT2_TRANSFER_FROM = 0x02;
    uint8 internal constant PERMIT2_PERMIT_BATCH  = 0x03;
    uint8 internal constant SWEEP             = 0x04;
    uint8 internal constant TRANSFER          = 0x05; // ERC20 transfer — never allow
    uint8 internal constant PAY_PORTION       = 0x06;
    /// @dev DEC-034: higher-precision sibling of `PAY_PORTION` (same input
    ///      layout: `(address token, address recipient, uint256 bipsOrAmount)`).
    ///      Accepted under the same wallet-only rule.
    uint8 internal constant PAY_PORTION_FULL_PRECISION = 0x07;
    uint8 internal constant V2_SWAP_EXACT_IN  = 0x08;
    uint8 internal constant V2_SWAP_EXACT_OUT = 0x09;
    uint8 internal constant PERMIT2_PERMIT    = 0x0A;
    uint8 internal constant WRAP_ETH          = 0x0B;
    uint8 internal constant UNWRAP_WETH       = 0x0C;
    uint8 internal constant PERMIT2_TRANSFER_FROM_BATCH = 0x0D;
    /// @dev DEC-034: canonical `BALANCE_CHECK_ERC20 = 0x0E`. Pre-DEC-034 this
    ///      constant was incorrectly set to `0x1A`, which meant a real
    ///      BALANCE_CHECK_ERC20 from a runner was rejected as UnknownCommand
    ///      while byte `0x1A` (currently unused by canonical UR) was silently
    ///      skipped.
    uint8 internal constant BALANCE_CHECK_ERC20 = 0x0E;

    /// @dev Mask for the command-type bits. Matches `Commands.COMMAND_TYPE_MASK`
    ///      in Uniswap's canonical source. Bit 7 (`0x80`) is the allow-revert
    ///      flag and is not part of the command type.
    uint8 internal constant COMMAND_TYPE_MASK = 0x7F;

    // ──────────────────────────────────────────────────────────────────────────
    // Magic recipient addresses
    // ──────────────────────────────────────────────────────────────────────────

    /// @dev address(1) — router maps this to its caller (the executor, not the wallet).
    ///      Never a safe recipient in the executor model. See contract-level docs (DEC-029).
    address internal constant MSG_SENDER = address(1);

    /// @dev address(2) — router maps this to itself. Any balance left here can be
    ///      swept by third parties in a later tx. Rejected everywhere (DEC-032).
    address internal constant ADDRESS_THIS = address(2);

    // ──────────────────────────────────────────────────────────────────────────
    // Errors
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice A swap or sweep recipient is neither the wallet, MSG_SENDER, nor ADDRESS_THIS.
    error RecipientNotWallet(address recipient, address wallet);

    /// @notice The commands and inputs arrays have different lengths.
    error CommandsInputsLengthMismatch(uint256 commandsLen, uint256 inputsLen);

    /// @notice An unexpected or unsupported command type was encountered.
    error UnknownCommand(uint8 commandType);

    /// @notice A command's input blob is too short to contain the expected fields.
    error CalldataTooShort(uint8 commandType, uint256 provided, uint256 required);

    /// @notice DEC-033: the `swap → unwrap-native` special-case was partially matched
    ///         but one of the structural conditions failed. The `gate` parameter
    ///         (Wave 7b) tells you WHICH check tripped — see the 5-gate table in
    ///         `_validateNativeUnwrapPattern`.
    error InvalidNativeUnwrapPattern(uint8 gate);

    /// @notice DEC-035: `value > 0` was passed to a Uniswap call but the command
    ///         sequence is not the exact `[WRAP_ETH(ADDRESS_THIS, value),
    ///         V{2,3}_SWAP_EXACT_IN(wallet, value, ..., path=[wrappedNative, ...],
    ///         payerIsUser=false)]` native-in shape, OR one of the structural
    ///         gates failed. The `gate` parameter (Wave 7b) tells you WHICH check
    ///         tripped — see the 12-gate table in `_validateNativeWrapPattern`.
    ///         Mirrors `InvalidNativeUnwrapPattern` for symmetric debug signal.
    error InvalidNativeWrapPattern(uint8 gate);

    /// @notice DEC-033: the V3 path bytes have an invalid length (must be
    ///         `20 + 23 * n` for n >= 1).
    error InvalidV3Path(uint256 length);

    /// @notice DEC-033: the V2 path `address[]` is shorter than 2 entries.
    error InvalidV2Path(uint256 length);

    // ──────────────────────────────────────────────────────────────────────────
    // Main entry point
    // ──────────────────────────────────────────────────────────────────────────

    /// @notice Validate every recipient in a Universal Router `execute` call.
    ///
    /// @param commands        The `bytes commands` parameter.
    /// @param inputs          The `bytes[] inputs` parameter.
    /// @param wallet          The user's smart account. All resolved recipients
    ///                        must equal this, except for the DEC-033 special
    ///                        case noted below.
    /// @param wrappedNative   Canonical wrapped-native ERC-20 for the current
    ///                        chain (WETH / WPOL). Used to pin the output token
    ///                        of the DEC-033 `swap → unwrap-native` pattern AND
    ///                        the input token of the DEC-035 native-in pattern.
    /// @param value           `msg.value` forwarded to UR by the executor. When
    ///                        non-zero DEC-035 forces the exact native-in shape.
    /// @param spendToken      The executor's declared `spendToken` for this
    ///                        call. DEC-035 requires `address(0)` on native-in.
    /// @param spendAmount     The executor's declared `spendAmount` for this
    ///                        call. DEC-035 requires `== value` on native-in
    ///                        (anchor of intent — makes the native input amount
    ///                        visible to runner logs, audits, and tests).
    ///
    /// @dev DEC-033 special case (`value == 0`):
    ///      `[V{2,3}_SWAP_EXACT_IN(recipient=ADDRESS_THIS, ..., path→wrappedNative,
    ///      ...), UNWRAP_WETH(recipient=wallet, amountMin)]` is accepted iff every
    ///      structural condition holds (output token pinned to `wrappedNative`,
    ///      `amountOutMin > 0`, `amountMin >= amountOutMin`, exact command bytes
    ///      with no flags).
    ///
    /// @dev DEC-035 special case (`value > 0`): the EXACT shape
    ///      `[WRAP_ETH(ADDRESS_THIS, value), V{2,3}_SWAP_EXACT_IN(wallet, value,
    ///      amountOutMin > 0, path=[wrappedNative, ...], payerIsUser=false)]` is
    ///      the ONLY shape accepted when `msg.value > 0`. Any other shape
    ///      reverts `InvalidNativeWrapPattern()` — there is no fall-through to
    ///      the general rule, because native input under any other shape
    ///      (approve, transfer, stake, ERC-20-only swap, odd Uniswap
    ///      composition) has no legitimate runner use case.
    ///
    ///      All other sequences (`value == 0` and not DEC-033) fall through to
    ///      the default DEC-032 rule (recipient == wallet on every command).
    function validateRecipients(
        bytes memory commands,
        bytes[] memory inputs,
        address wallet,
        address wrappedNative,
        uint256 value,
        address spendToken,
        uint256 spendAmount
    ) internal pure {
        uint256 len = commands.length;

        if (len != inputs.length) {
            revert CommandsInputsLengthMismatch(len, inputs.length);
        }

        // DEC-035: native input — the ONLY accepted shape is
        // `[WRAP_ETH(ADDRESS_THIS, value), V{2,3}_SWAP_EXACT_IN(wallet, value,
        // ..., path=[wrappedNative, ...], payerIsUser=false)]`. Any other shape
        // reverts, regardless of whether a looser interpretation of the general
        // rule would have passed. Native value on `approve`, `transfer`,
        // `stake`, ERC-20-only swap, or any other Uniswap composition has no
        // legitimate runner use case.
        if (value > 0) {
            _validateNativeWrapPattern(
                commands, inputs, wallet, wrappedNative, value, spendToken, spendAmount
            );
            return;
        }

        // DEC-033: try the atomic `swap → unwrap-native` special case first.
        // Matches only exact 2-command sequences with no flag bits. If it
        // matches AND validates, we're done. If it matches STRUCTURALLY but
        // fails a check, we revert — we never fall through to the general rule
        // because the structural shape is unambiguous.
        if (len == 2 && _matchesNativeUnwrapPattern(commands)) {
            _validateNativeUnwrapPattern(commands, inputs, wallet, wrappedNative);
            return;
        }

        for (uint256 i = 0; i < len; i++) {
            // Mask off the flag bits (allow-revert, etc.) — only bottom 5 bits are the type.
            uint8 cmdType = uint8(commands[i]) & COMMAND_TYPE_MASK;
            bytes memory input = inputs[i];

            if (
                cmdType == V3_SWAP_EXACT_IN  ||
                cmdType == V3_SWAP_EXACT_OUT ||
                cmdType == V2_SWAP_EXACT_IN  ||
                cmdType == V2_SWAP_EXACT_OUT
            ) {
                // ABI layout for V3 / V2 swaps:
                //   offset  0: address recipient   ← validate (wallet-only per DEC-032)
                //   offset 32: uint256 amountIn / amountOut
                //   offset 64: uint256 amountOutMin / amountInMax
                //   (+ dynamic path data)
                _requireMinLength(cmdType, input, 32);
                address recipient = _decodeAddress(cmdType, input, 0);
                _requireWalletRecipient(recipient, wallet);

            } else if (
                cmdType == SWEEP ||
                cmdType == PAY_PORTION ||
                cmdType == PAY_PORTION_FULL_PRECISION
            ) {
                // ABI layout for SWEEP / PAY_PORTION / PAY_PORTION_FULL_PRECISION:
                //   offset  0: address token
                //   offset 32: address recipient   ← validate
                //   offset 64: uint256 amountMin / bips / high-precision bips
                _requireMinLength(cmdType, input, 64);
                address recipient = _decodeAddress(cmdType, input, 32);
                _requireWalletRecipient(recipient, wallet);

            } else if (cmdType == UNWRAP_WETH) {
                // ABI layout for UNWRAP_WETH:
                //   offset  0: address recipient   ← validate
                //   offset 32: uint256 amountMin
                _requireMinLength(cmdType, input, 32);
                address recipient = _decodeAddress(cmdType, input, 0);
                _requireWalletRecipient(recipient, wallet);

            } else if (cmdType == WRAP_ETH) {
                // DEC-032: previously skipped. Router wraps ETH (held from msg.value)
                // to WETH and sends to `recipient`. If not validated, executor-held ETH
                // routes to an attacker as WETH. ABI layout:
                //   offset  0: address recipient   ← validate
                //   offset 32: uint256 amountMin
                _requireMinLength(cmdType, input, 32);
                address recipient = _decodeAddress(cmdType, input, 0);
                _requireWalletRecipient(recipient, wallet);

            } else if (cmdType == PERMIT2_TRANSFER_FROM) {
                // DEC-032: previously skipped. Router calls
                // `Permit2.transferFrom(msg.sender=executor, recipient, amount, token)`
                // so executor-approved Permit2 allowances can be routed to arbitrary
                // recipients unless validated. ABI layout:
                //   offset  0: address token
                //   offset 32: address recipient   ← validate
                //   offset 64: uint160 amount
                _requireMinLength(cmdType, input, 64);
                address recipient = _decodeAddress(cmdType, input, 32);
                _requireWalletRecipient(recipient, wallet);

            } else if (cmdType == TRANSFER || cmdType == PERMIT2_TRANSFER_FROM_BATCH) {
                // ERC-20 TRANSFER inside UR: never allowed (executor's own transfer
                // goes through `_validateErc20`, not UR).
                // PERMIT2_TRANSFER_FROM_BATCH: an `AllowanceTransferDetails[]` where
                // each entry carries a `to` recipient. Per-entry decoding is feasible
                // but the attack surface is narrow enough that v1 rejects the command
                // outright; add decoding in a future pass if needed.
                revert UnknownCommand(cmdType);

            } else if (
                cmdType == PERMIT2_PERMIT ||
                cmdType == PERMIT2_PERMIT_BATCH ||
                cmdType == BALANCE_CHECK_ERC20
            ) {
                // Safe to skip:
                // - PERMIT2_PERMIT / PERMIT2_PERMIT_BATCH: pure signature-based allowance
                //   grants. Signer is recovered from the signature, so an attacker cannot
                //   forge an executor signature to move executor-owned allowances.
                // - BALANCE_CHECK_ERC20: read-only balance assertion.
                continue;

            } else {
                // Unknown command — unknown layout, can't validate. Revert to be safe.
                revert UnknownCommand(cmdType);
            }
        }
    }

    // ──────────────────────────────────────────────────────────────────────────
    // Internal helpers
    // ──────────────────────────────────────────────────────────────────────────

    /// @dev Decode a clean `address` from ABI-encoded memory at a given byte offset.
    ///
    ///      In EVM memory, a `bytes` variable is laid out as:
    ///        [ptr]      : uint256 length
    ///        [ptr + 32] : actual bytes data
    ///
    ///      So to read word at logical offset `offset` from the byte data, we load from
    ///      `data_pointer + 32 + offset`.
    ///
    ///      Security: revert on dirty high bits (non-zero bits 160–255) to prevent
    ///      bypass via crafted address encodings.
    function _decodeAddress(uint8 cmdType, bytes memory data, uint256 offset) private pure returns (address) {
        if (data.length < offset + 32) revert CalldataTooShort(cmdType, data.length, offset + 32);
        uint256 raw;
        assembly ("memory-safe") {
            // `data` in memory: first 32 bytes = length field, then actual content.
            // data+32 = start of content. data+32+offset = our target word.
            raw := mload(add(add(data, 0x20), offset))
        }
        // Reject dirty high bits — protects against crafted encodings where
        // address(uint160(raw)) == wallet but upper bits are non-zero.
        if (raw >> 160 != 0) {
            revert RecipientNotWallet(address(uint160(raw)), address(0));
        }
        return address(uint160(raw));
    }

    /// @dev Wallet-only rule (DEC-032): recipient MUST equal `wallet`. Both
    ///      `MSG_SENDER` (resolves to executor) and `ADDRESS_THIS` (resolves to the
    ///      public Universal Router, whose balance is sweepable by third parties)
    ///      are rejected alongside any attacker-controlled address.
    function _requireWalletRecipient(address recipient, address wallet) private pure {
        if (recipient != wallet) {
            revert RecipientNotWallet(recipient, wallet);
        }
    }

    /// @dev Revert if the input blob is shorter than the required minimum.
    function _requireMinLength(uint8 cmdType, bytes memory data, uint256 required) private pure {
        if (data.length < required) {
            revert CalldataTooShort(cmdType, data.length, required);
        }
    }

    // ──────────────────────────────────────────────────────────────────────────
    // DEC-033 — atomic `swap → unwrap-native` special case
    // ──────────────────────────────────────────────────────────────────────────

    /// @dev Structural check: does this 2-command sequence look like the
    ///      DEC-033 pattern? The command bytes must match EXACTLY (no flag
    ///      bits, no masking). EXACT_OUT variants are not allowed in the first
    ///      pass; add later with explicit amountIn coordination if needed.
    function _matchesNativeUnwrapPattern(bytes memory commands) private pure returns (bool) {
        uint8 c0 = uint8(commands[0]);
        uint8 c1 = uint8(commands[1]);
        return (c0 == V3_SWAP_EXACT_IN || c0 == V2_SWAP_EXACT_IN) && c1 == UNWRAP_WETH;
    }

    /// @dev Full validation of the DEC-033 2-command sequence. Reverts
    ///      `InvalidNativeUnwrapPattern(gate)` on any structural-but-invalid
    ///      match. Gate codes (Wave 7b):
    ///        1 = swap.recipient != ADDRESS_THIS
    ///        2 = path output token != wrappedNative
    ///        3 = unwrap.recipient != wallet
    ///        4 = swap.amountOutMin == 0
    ///        5 = unwrap.amountMin < swap.amountOutMin
    function _validateNativeUnwrapPattern(
        bytes memory commands,
        bytes[] memory inputs,
        address wallet,
        address wrappedNative
    ) private pure {
        bool isV3 = uint8(commands[0]) == V3_SWAP_EXACT_IN;

        // Decode the swap input.
        address swapRecipient;
        uint256 amountOutMin;
        address outputToken;
        if (isV3) {
            bytes memory path;
            // V3_SWAP_EXACT_IN inputs: (address recipient, uint256 amountIn,
            //                           uint256 amountOutMin, bytes path, bool payerIsUser)
            (swapRecipient, , amountOutMin, path, ) =
                abi.decode(inputs[0], (address, uint256, uint256, bytes, bool));
            outputToken = _v3PathOutput(path);
        } else {
            address[] memory path;
            // V2_SWAP_EXACT_IN inputs: (address recipient, uint256 amountIn,
            //                           uint256 amountOutMin, address[] path, bool payerIsUser)
            (swapRecipient, , amountOutMin, path, ) =
                abi.decode(inputs[0], (address, uint256, uint256, address[], bool));
            if (path.length < 2) revert InvalidV2Path(path.length);
            outputToken = path[path.length - 1];
        }

        // Decode the unwrap input: (address recipient, uint256 amountMin)
        (address unwrapRecipient, uint256 amountMin) =
            abi.decode(inputs[1], (address, uint256));

        // Structural gates — if any fails, the special case is rejected
        // outright (we never fall through to the general rule).
        if (swapRecipient != ADDRESS_THIS)     revert InvalidNativeUnwrapPattern(1);
        if (outputToken != wrappedNative)      revert InvalidNativeUnwrapPattern(2);
        if (unwrapRecipient != wallet)         revert InvalidNativeUnwrapPattern(3);
        if (amountOutMin == 0)                 revert InvalidNativeUnwrapPattern(4);
        if (amountMin < amountOutMin)          revert InvalidNativeUnwrapPattern(5);
    }

    /// @dev Extract the output token (last 20 bytes) from a V3 path. V3 packs
    ///      pairs as `tokenIn (20) | fee (3) | tokenMid (20) | fee (3) | ... |
    ///      tokenOut (20)`. Total length must equal `20 + 23 * n` for n >= 1.
    ///
    ///      Memory-safety note: the `mload` reads 32 bytes starting at
    ///      `path + 0x20 + pathLen - 20`. For some valid `pathLen` values
    ///      (e.g. 89, 158, 227 — i.e. where `pathLen + 12` exceeds the
    ///      `ceil(pathLen / 32) * 32` allocation tail), up to 12 bytes of that
    ///      32-byte load sit past the allocated tail of `path`. Those trailing
    ///      bytes are always discarded by `shr(96, ...)` (the output-address
    ///      fits in the top 20 bytes). Under EVM semantics memory past any
    ///      touched region reads back as zero (or whatever the next live
    ///      allocation stored there), so we never assume a value — we only use
    ///      the top 20 bytes. The `"memory-safe"` annotation is accurate
    ///      because the block never writes memory; Solidity's memory-safety
    ///      contract only constrains writes into compiler-reserved regions.
    function _v3PathOutput(bytes memory path) private pure returns (address outputToken) {
        uint256 pathLen = _requireValidV3PathLength(path);
        assembly ("memory-safe") {
            let dataPtr := add(path, 0x20)
            let lastWordPtr := add(dataPtr, sub(pathLen, 20))
            outputToken := shr(96, mload(lastWordPtr))
        }
    }

    /// @dev Shared length check for V3 packed paths (Wave 7b). Canonical
    ///      layout is `tokenIn(20) | fee(3) | [tokenMid(20) | fee(3) | ...] |
    ///      tokenOut(20)`, so valid lengths are `20 + 23 * n` for n >= 1. The
    ///      minimum `43` corresponds to the single-hop case. Reverts
    ///      `InvalidV3Path(length)` on any other length.
    function _requireValidV3PathLength(bytes memory path) private pure returns (uint256 pathLen) {
        pathLen = path.length;
        if (pathLen < 43 || (pathLen - 20) % 23 != 0) revert InvalidV3Path(pathLen);
    }

    // ──────────────────────────────────────────────────────────────────────────
    // DEC-035 — atomic native → ERC-20 `wrap → swap` special case
    //
    // The executor forwards `msg.value` native ETH to UR. UR's WRAP_ETH command
    // wraps into WETH held by UR itself; the subsequent swap (with
    // `payerIsUser = false`) consumes UR's own WETH balance and outputs to the
    // wallet. This is the only legitimate reason to send native value through
    // the executor → UR path, so ANY other shape with `value > 0` reverts.
    //
    // Twelve gates (Wave 7b: each reverts `InvalidNativeWrapPattern(gate)` with
    // the gate code, so runners, tests, and debuggers see exactly which check
    // tripped without re-running against a modified contract):
    //   G1 (1):  commands.length == 2                           (shape anchor)
    //   G2 (2):  commands[0] == WRAP_ETH                        (exact byte, no flag)
    //   G3 (3):  commands[1] ∈ {V3_SWAP_EXACT_IN, V2_SWAP_EXACT_IN}  (exact byte, no flag)
    //   E1 (4):  spendToken == address(0)                       (no ERC-20 pull)
    //   E2 (5):  spendAmount == value                           (intent anchor)
    //   W1 (6):  wrap.recipient == ADDRESS_THIS                 (UR holds the WETH)
    //   W2 (7):  wrap.amount == value                           (no dust on UR)
    //   S1 (8):  swap.recipient == wallet                       (output → user)
    //   S2 (9):  swap.amountIn == value                         (consume exactly the wrap)
    //   S3 (10): swap.amountOutMin > 0                          (slippage floor non-zero)
    //   S4 (11): swap.payerIsUser == false                      (router-held balance)
    //   S5 (12): path INPUT token == wrappedNative              (WETH in, any ERC-20 out)
    //
    // EXACT_OUT variants are NOT in the accepted set — they'd require
    // amountOut / amountInMax coordination that has no present product need.
    // ──────────────────────────────────────────────────────────────────────────

    function _validateNativeWrapPattern(
        bytes memory commands,
        bytes[] memory inputs,
        address wallet,
        address wrappedNative,
        uint256 value,
        address spendToken,
        uint256 spendAmount
    ) private pure {
        // G1 — exact length. Must come first or the commands[] accesses below
        // could out-of-bounds. inputs[].length already equals commands[].length
        // from the caller's length-mismatch check.
        if (commands.length != 2) revert InvalidNativeWrapPattern(1);

        // G2 — WRAP_ETH byte exact, no flag bits (reject `0x80 | 0x0B`).
        if (uint8(commands[0]) != WRAP_ETH) revert InvalidNativeWrapPattern(2);

        // G3 — V3 or V2 EXACT_IN byte exact, no flag bits.
        uint8 c1 = uint8(commands[1]);
        bool isV3 = c1 == V3_SWAP_EXACT_IN;
        if (!isV3 && c1 != V2_SWAP_EXACT_IN) revert InvalidNativeWrapPattern(3);

        // E1 — no ERC-20 pull. The executor must NOT also be pulling an ERC-20
        // alongside a native swap; that would be a hybrid shape with no
        // legitimate runner use case.
        if (spendToken != address(0)) revert InvalidNativeWrapPattern(4);

        // E2 — intent anchor. `spendAmount == value` is not load-bearing for
        // fund-flow correctness (spendToken == 0 already disables pull), but
        // pinning it makes the native input visible and auditable in runner
        // logs / tests / post-mortem without reaching into calldata.
        if (spendAmount != value) revert InvalidNativeWrapPattern(5);

        // Wave 7a: pre-decode length guards. `abi.decode` on an undersized blob
        // would revert with a raw EVM panic (0x21/0x32), breaking the DEC-035
        // promise that "any deviation reverts with a typed error." Bound the
        // minimum size of the static portion here so malformed input produces
        // `CalldataTooShort(cmdType, provided, required)` — `InvalidNativeWrap
        // Pattern()` remains reserved for actual gate-semantic failures.
        //
        //   inputs[0] static portion: (address, uint256)                    = 64
        //   inputs[1] static portion: (address, uint256, uint256, bytes|address[], bool)
        //                             = 5 × 32                              = 160
        //
        // The dynamic tail (V3 path bytes / V2 address[] data) is validated
        // post-decode by `_v3PathInput` (`InvalidV3Path`) and the `path.length
        // < 2` check (`InvalidV2Path`) respectively; abi.decode still panics
        // on a grossly-malformed tail but the most-common "blob is just
        // shorter than the static layout" case is caught cleanly here.
        _requireMinLength(WRAP_ETH, inputs[0], 64);
        _requireMinLength(c1, inputs[1], 160);

        // WRAP_ETH inputs[0]: (address recipient, uint256 amount)
        (address wrapRecipient, uint256 wrapAmount) = abi.decode(inputs[0], (address, uint256));
        // W1
        if (wrapRecipient != ADDRESS_THIS) revert InvalidNativeWrapPattern(6);
        // W2
        if (wrapAmount != value) revert InvalidNativeWrapPattern(7);

        // Swap inputs[1]: (address recipient, uint256 amountIn, uint256 amountOutMin,
        //                  bytes|address[] path, bool payerIsUser)
        address swapRecipient;
        uint256 amountIn;
        uint256 amountOutMin;
        bool payerIsUser;
        address inputToken;
        if (isV3) {
            bytes memory path;
            (swapRecipient, amountIn, amountOutMin, path, payerIsUser) =
                abi.decode(inputs[1], (address, uint256, uint256, bytes, bool));
            inputToken = _v3PathInput(path);
        } else {
            address[] memory path;
            (swapRecipient, amountIn, amountOutMin, path, payerIsUser) =
                abi.decode(inputs[1], (address, uint256, uint256, address[], bool));
            if (path.length < 2) revert InvalidV2Path(path.length);
            inputToken = path[0];
        }

        // S1 — output to wallet (central invariant). S2 — consume the wrap
        // exactly; mismatch either strands dust on UR (attacker-sweepable in a
        // later tx) or reverts UR mid-swap on underfunding. S3 — non-zero
        // slippage floor so the swap can't silently collapse. S4 — payerIsUser
        // must be false so UR consumes its own WRAP_ETH-deposited WETH instead
        // of trying to pull from the executor via Permit2. S5 — input token
        // pinned to `wrappedNative` (the WETH we just deposited on UR).
        if (swapRecipient != wallet)         revert InvalidNativeWrapPattern(8);
        if (amountIn != value)               revert InvalidNativeWrapPattern(9);
        if (amountOutMin == 0)               revert InvalidNativeWrapPattern(10);
        if (payerIsUser)                     revert InvalidNativeWrapPattern(11);
        if (inputToken != wrappedNative)     revert InvalidNativeWrapPattern(12);
    }

    /// @dev Extract the INPUT token (first 20 bytes) from a V3 path. Mirror of
    ///      `_v3PathOutput`; length check shared via `_requireValidV3PathLength`.
    ///      Memory-safety: the `mload` at `path + 0x20` reads the first full
    ///      32-byte word, which is always strictly within the allocated `bytes
    ///      memory` region for any `pathLen >= 32` — and the length check
    ///      above guarantees `pathLen >= 43 >= 32`. `shr(96, ...)` discards the
    ///      trailing 12 bytes (first fee tag + head of tokenMid) since only
    ///      the top 20 bytes are the address. Unlike `_v3PathOutput` there is
    ///      no allocation-tail read, so the `memory-safe` annotation is
    ///      strictly cleaner here than in the output variant.
    function _v3PathInput(bytes memory path) private pure returns (address inputToken) {
        _requireValidV3PathLength(path);
        assembly ("memory-safe") {
            inputToken := shr(96, mload(add(path, 0x20)))
        }
    }
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/interfaces/IERC1363.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.4.0) (interfaces/IERC1363.sol)

pragma solidity >=0.6.2;

import {IERC20} from "./IERC20.sol";
import {IERC165} from "./IERC165.sol";

/**
 * @title IERC1363
 * @dev Interface of the ERC-1363 standard as defined in the https://eips.ethereum.org/EIPS/eip-1363[ERC-1363].
 *
 * Defines an extension interface for ERC-20 tokens that supports executing code on a recipient contract
 * after `transfer` or `transferFrom`, or code on a spender contract after `approve`, in a single transaction.
 */
interface IERC1363 is IERC20, IERC165 {
    /*
     * Note: the ERC-165 identifier for this interface is 0xb0202a11.
     * 0xb0202a11 ===
     *   bytes4(keccak256('transferAndCall(address,uint256)')) ^
     *   bytes4(keccak256('transferAndCall(address,uint256,bytes)')) ^
     *   bytes4(keccak256('transferFromAndCall(address,address,uint256)')) ^
     *   bytes4(keccak256('transferFromAndCall(address,address,uint256,bytes)')) ^
     *   bytes4(keccak256('approveAndCall(address,uint256)')) ^
     *   bytes4(keccak256('approveAndCall(address,uint256,bytes)'))
     */

    /**
     * @dev Moves a `value` amount of tokens from the caller's account to `to`
     * and then calls {IERC1363Receiver-onTransferReceived} on `to`.
     * @param to The address which you want to transfer to.
     * @param value The amount of tokens to be transferred.
     * @return A boolean value indicating whether the operation succeeded unless throwing.
     */
    function transferAndCall(address to, uint256 value) external returns (bool);

    /**
     * @dev Moves a `value` amount of tokens from the caller's account to `to`
     * and then calls {IERC1363Receiver-onTransferReceived} on `to`.
     * @param to The address which you want to transfer to.
     * @param value The amount of tokens to be transferred.
     * @param data Additional data with no specified format, sent in call to `to`.
     * @return A boolean value indicating whether the operation succeeded unless throwing.
     */
    function transferAndCall(address to, uint256 value, bytes calldata data) external returns (bool);

    /**
     * @dev Moves a `value` amount of tokens from `from` to `to` using the allowance mechanism
     * and then calls {IERC1363Receiver-onTransferReceived} on `to`.
     * @param from The address which you want to send tokens from.
     * @param to The address which you want to transfer to.
     * @param value The amount of tokens to be transferred.
     * @return A boolean value indicating whether the operation succeeded unless throwing.
     */
    function transferFromAndCall(address from, address to, uint256 value) external returns (bool);

    /**
     * @dev Moves a `value` amount of tokens from `from` to `to` using the allowance mechanism
     * and then calls {IERC1363Receiver-onTransferReceived} on `to`.
     * @param from The address which you want to send tokens from.
     * @param to The address which you want to transfer to.
     * @param value The amount of tokens to be transferred.
     * @param data Additional data with no specified format, sent in call to `to`.
     * @return A boolean value indicating whether the operation succeeded unless throwing.
     */
    function transferFromAndCall(address from, address to, uint256 value, bytes calldata data) external returns (bool);

    /**
     * @dev Sets a `value` amount of tokens as the allowance of `spender` over the
     * caller's tokens and then calls {IERC1363Spender-onApprovalReceived} on `spender`.
     * @param spender The address which will spend the funds.
     * @param value The amount of tokens to be spent.
     * @return A boolean value indicating whether the operation succeeded unless throwing.
     */
    function approveAndCall(address spender, uint256 value) external returns (bool);

    /**
     * @dev Sets a `value` amount of tokens as the allowance of `spender` over the
     * caller's tokens and then calls {IERC1363Spender-onApprovalReceived} on `spender`.
     * @param spender The address which will spend the funds.
     * @param value The amount of tokens to be spent.
     * @param data Additional data with no specified format, sent in call to `spender`.
     * @return A boolean value indicating whether the operation succeeded unless throwing.
     */
    function approveAndCall(address spender, uint256 value, bytes calldata data) external returns (bool);
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/utils/StorageSlot.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.1.0) (utils/StorageSlot.sol)
// This file was procedurally generated from scripts/generate/templates/StorageSlot.js.

pragma solidity ^0.8.20;

/**
 * @dev Library for reading and writing primitive types to specific storage slots.
 *
 * Storage slots are often used to avoid storage conflict when dealing with upgradeable contracts.
 * This library helps with reading and writing to such slots without the need for inline assembly.
 *
 * The functions in this library return Slot structs that contain a `value` member that can be used to read or write.
 *
 * Example usage to set ERC-1967 implementation slot:
 * ```solidity
 * contract ERC1967 {
 *     // Define the slot. Alternatively, use the SlotDerivation library to derive the slot.
 *     bytes32 internal constant _IMPLEMENTATION_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;
 *
 *     function _getImplementation() internal view returns (address) {
 *         return StorageSlot.getAddressSlot(_IMPLEMENTATION_SLOT).value;
 *     }
 *
 *     function _setImplementation(address newImplementation) internal {
 *         require(newImplementation.code.length > 0);
 *         StorageSlot.getAddressSlot(_IMPLEMENTATION_SLOT).value = newImplementation;
 *     }
 * }
 * ```
 *
 * TIP: Consider using this library along with {SlotDerivation}.
 */
library StorageSlot {
    struct AddressSlot {
        address value;
    }

    struct BooleanSlot {
        bool value;
    }

    struct Bytes32Slot {
        bytes32 value;
    }

    struct Uint256Slot {
        uint256 value;
    }

    struct Int256Slot {
        int256 value;
    }

    struct StringSlot {
        string value;
    }

    struct BytesSlot {
        bytes value;
    }

    /**
     * @dev Returns an `AddressSlot` with member `value` located at `slot`.
     */
    function getAddressSlot(bytes32 slot) internal pure returns (AddressSlot storage r) {
        assembly ("memory-safe") {
            r.slot := slot
        }
    }

    /**
     * @dev Returns a `BooleanSlot` with member `value` located at `slot`.
     */
    function getBooleanSlot(bytes32 slot) internal pure returns (BooleanSlot storage r) {
        assembly ("memory-safe") {
            r.slot := slot
        }
    }

    /**
     * @dev Returns a `Bytes32Slot` with member `value` located at `slot`.
     */
    function getBytes32Slot(bytes32 slot) internal pure returns (Bytes32Slot storage r) {
        assembly ("memory-safe") {
            r.slot := slot
        }
    }

    /**
     * @dev Returns a `Uint256Slot` with member `value` located at `slot`.
     */
    function getUint256Slot(bytes32 slot) internal pure returns (Uint256Slot storage r) {
        assembly ("memory-safe") {
            r.slot := slot
        }
    }

    /**
     * @dev Returns a `Int256Slot` with member `value` located at `slot`.
     */
    function getInt256Slot(bytes32 slot) internal pure returns (Int256Slot storage r) {
        assembly ("memory-safe") {
            r.slot := slot
        }
    }

    /**
     * @dev Returns a `StringSlot` with member `value` located at `slot`.
     */
    function getStringSlot(bytes32 slot) internal pure returns (StringSlot storage r) {
        assembly ("memory-safe") {
            r.slot := slot
        }
    }

    /**
     * @dev Returns an `StringSlot` representation of the string storage pointer `store`.
     */
    function getStringSlot(string storage store) internal pure returns (StringSlot storage r) {
        assembly ("memory-safe") {
            r.slot := store.slot
        }
    }

    /**
     * @dev Returns a `BytesSlot` with member `value` located at `slot`.
     */
    function getBytesSlot(bytes32 slot) internal pure returns (BytesSlot storage r) {
        assembly ("memory-safe") {
            r.slot := slot
        }
    }

    /**
     * @dev Returns an `BytesSlot` representation of the bytes storage pointer `store`.
     */
    function getBytesSlot(bytes storage store) internal pure returns (BytesSlot storage r) {
        assembly ("memory-safe") {
            r.slot := store.slot
        }
    }
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/utils/Context.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.0.1) (utils/Context.sol)

pragma solidity ^0.8.20;

/**
 * @dev Provides information about the current execution context, including the
 * sender of the transaction and its data. While these are generally available
 * via msg.sender and msg.data, they should not be accessed in such a direct
 * manner, since when dealing with meta-transactions the account sending and
 * paying for execution may not be the actual sender (as far as an application
 * is concerned).
 *
 * This contract is only required for intermediate, library-like contracts.
 */
abstract contract Context {
    function _msgSender() internal view virtual returns (address) {
        return msg.sender;
    }

    function _msgData() internal view virtual returns (bytes calldata) {
        return msg.data;
    }

    function _contextSuffixLength() internal view virtual returns (uint256) {
        return 0;
    }
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/utils/Strings.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.6.0) (utils/Strings.sol)

pragma solidity ^0.8.24;

import {Math} from "./math/Math.sol";
import {SafeCast} from "./math/SafeCast.sol";
import {SignedMath} from "./math/SignedMath.sol";
import {Bytes} from "./Bytes.sol";

/**
 * @dev String operations.
 */
library Strings {
    using SafeCast for *;

    bytes16 private constant HEX_DIGITS = "0123456789abcdef";
    uint8 private constant ADDRESS_LENGTH = 20;
    uint256 private constant SPECIAL_CHARS_LOOKUP =
        0xffffffff | // first 32 bits corresponding to the control characters (U+0000 to U+001F)
            (1 << 0x22) | // double quote
            (1 << 0x5c); // backslash

    /**
     * @dev The `value` string doesn't fit in the specified `length`.
     */
    error StringsInsufficientHexLength(uint256 value, uint256 length);

    /**
     * @dev The string being parsed contains characters that are not in scope of the given base.
     */
    error StringsInvalidChar();

    /**
     * @dev The string being parsed is not a properly formatted address.
     */
    error StringsInvalidAddressFormat();

    /**
     * @dev Converts a `uint256` to its ASCII `string` decimal representation.
     */
    function toString(uint256 value) internal pure returns (string memory) {
        unchecked {
            uint256 length = Math.log10(value) + 1;
            string memory buffer = new string(length);
            uint256 ptr;
            assembly ("memory-safe") {
                ptr := add(add(buffer, 0x20), length)
            }
            while (true) {
                ptr--;
                assembly ("memory-safe") {
                    mstore8(ptr, byte(mod(value, 10), HEX_DIGITS))
                }
                value /= 10;
                if (value == 0) break;
            }
            return buffer;
        }
    }

    /**
     * @dev Converts a `int256` to its ASCII `string` decimal representation.
     */
    function toStringSigned(int256 value) internal pure returns (string memory) {
        return string.concat(value < 0 ? "-" : "", toString(SignedMath.abs(value)));
    }

    /**
     * @dev Converts a `uint256` to its ASCII `string` hexadecimal representation.
     */
    function toHexString(uint256 value) internal pure returns (string memory) {
        unchecked {
            return toHexString(value, Math.log256(value) + 1);
        }
    }

    /**
     * @dev Converts a `uint256` to its ASCII `string` hexadecimal representation with fixed length.
     */
    function toHexString(uint256 value, uint256 length) internal pure returns (string memory) {
        uint256 localValue = value;
        bytes memory buffer = new bytes(2 * length + 2);
        buffer[0] = "0";
        buffer[1] = "x";
        for (uint256 i = 2 * length + 1; i > 1; --i) {
            buffer[i] = HEX_DIGITS[localValue & 0xf];
            localValue >>= 4;
        }
        if (localValue != 0) {
            revert StringsInsufficientHexLength(value, length);
        }
        return string(buffer);
    }

    /**
     * @dev Converts an `address` with fixed length of 20 bytes to its not checksummed ASCII `string` hexadecimal
     * representation.
     */
    function toHexString(address addr) internal pure returns (string memory) {
        return toHexString(uint256(uint160(addr)), ADDRESS_LENGTH);
    }

    /**
     * @dev Converts an `address` with fixed length of 20 bytes to its checksummed ASCII `string` hexadecimal
     * representation, according to EIP-55.
     */
    function toChecksumHexString(address addr) internal pure returns (string memory) {
        bytes memory buffer = bytes(toHexString(addr));

        // hash the hex part of buffer (skip length + 2 bytes, length 40)
        uint256 hashValue;
        assembly ("memory-safe") {
            hashValue := shr(96, keccak256(add(buffer, 0x22), 40))
        }

        for (uint256 i = 41; i > 1; --i) {
            // possible values for buffer[i] are 48 (0) to 57 (9) and 97 (a) to 102 (f)
            if (hashValue & 0xf > 7 && uint8(buffer[i]) > 96) {
                // case shift by xoring with 0x20
                buffer[i] ^= 0x20;
            }
            hashValue >>= 4;
        }
        return string(buffer);
    }

    /**
     * @dev Converts a `bytes` buffer to its ASCII `string` hexadecimal representation.
     */
    function toHexString(bytes memory input) internal pure returns (string memory) {
        unchecked {
            bytes memory buffer = new bytes(2 * input.length + 2);
            buffer[0] = "0";
            buffer[1] = "x";
            for (uint256 i = 0; i < input.length; ++i) {
                uint8 v = uint8(input[i]);
                buffer[2 * i + 2] = HEX_DIGITS[v >> 4];
                buffer[2 * i + 3] = HEX_DIGITS[v & 0xf];
            }
            return string(buffer);
        }
    }

    /**
     * @dev Returns true if the two strings are equal.
     */
    function equal(string memory a, string memory b) internal pure returns (bool) {
        return Bytes.equal(bytes(a), bytes(b));
    }

    /**
     * @dev Parse a decimal string and returns the value as a `uint256`.
     *
     * Requirements:
     * - The string must be formatted as `[0-9]*`
     * - The result must fit into an `uint256` type
     */
    function parseUint(string memory input) internal pure returns (uint256) {
        return parseUint(input, 0, bytes(input).length);
    }

    /**
     * @dev Variant of {parseUint-string} that parses a substring of `input` located between position `begin` (included) and
     * `end` (excluded).
     *
     * Requirements:
     * - The substring must be formatted as `[0-9]*`
     * - The result must fit into an `uint256` type
     */
    function parseUint(string memory input, uint256 begin, uint256 end) internal pure returns (uint256) {
        (bool success, uint256 value) = tryParseUint(input, begin, end);
        if (!success) revert StringsInvalidChar();
        return value;
    }

    /**
     * @dev Variant of {parseUint-string} that returns false if the parsing fails because of an invalid character.
     *
     * NOTE: This function will revert if the result does not fit in a `uint256`.
     */
    function tryParseUint(string memory input) internal pure returns (bool success, uint256 value) {
        return _tryParseUintUncheckedBounds(input, 0, bytes(input).length);
    }

    /**
     * @dev Variant of {parseUint-string-uint256-uint256} that returns false if the parsing fails because of an invalid
     * character.
     *
     * NOTE: This function will revert if the result does not fit in a `uint256`.
     */
    function tryParseUint(
        string memory input,
        uint256 begin,
        uint256 end
    ) internal pure returns (bool success, uint256 value) {
        if (end > bytes(input).length || begin > end) return (false, 0);
        return _tryParseUintUncheckedBounds(input, begin, end);
    }

    /**
     * @dev Implementation of {tryParseUint-string-uint256-uint256} that does not check bounds. Caller should make sure that
     * `begin <= end <= input.length`. Other inputs would result in undefined behavior.
     */
    function _tryParseUintUncheckedBounds(
        string memory input,
        uint256 begin,
        uint256 end
    ) private pure returns (bool success, uint256 value) {
        bytes memory buffer = bytes(input);

        uint256 result = 0;
        for (uint256 i = begin; i < end; ++i) {
            uint8 chr = _tryParseChr(bytes1(_unsafeReadBytesOffset(buffer, i)));
            if (chr > 9) return (false, 0);
            result *= 10;
            result += chr;
        }
        return (true, result);
    }

    /**
     * @dev Parse a decimal string and returns the value as a `int256`.
     *
     * Requirements:
     * - The string must be formatted as `[-+]?[0-9]*`
     * - The result must fit in an `int256` type.
     */
    function parseInt(string memory input) internal pure returns (int256) {
        return parseInt(input, 0, bytes(input).length);
    }

    /**
     * @dev Variant of {parseInt-string} that parses a substring of `input` located between position `begin` (included) and
     * `end` (excluded).
     *
     * Requirements:
     * - The substring must be formatted as `[-+]?[0-9]*`
     * - The result must fit in an `int256` type.
     */
    function parseInt(string memory input, uint256 begin, uint256 end) internal pure returns (int256) {
        (bool success, int256 value) = tryParseInt(input, begin, end);
        if (!success) revert StringsInvalidChar();
        return value;
    }

    /**
     * @dev Variant of {parseInt-string} that returns false if the parsing fails because of an invalid character or if
     * the result does not fit in a `int256`.
     *
     * NOTE: This function will revert if the absolute value of the result does not fit in a `uint256`.
     */
    function tryParseInt(string memory input) internal pure returns (bool success, int256 value) {
        return _tryParseIntUncheckedBounds(input, 0, bytes(input).length);
    }

    uint256 private constant ABS_MIN_INT256 = 2 ** 255;

    /**
     * @dev Variant of {parseInt-string-uint256-uint256} that returns false if the parsing fails because of an invalid
     * character or if the result does not fit in a `int256`.
     *
     * NOTE: This function will revert if the absolute value of the result does not fit in a `uint256`.
     */
    function tryParseInt(
        string memory input,
        uint256 begin,
        uint256 end
    ) internal pure returns (bool success, int256 value) {
        if (end > bytes(input).length || begin > end) return (false, 0);
        return _tryParseIntUncheckedBounds(input, begin, end);
    }

    /**
     * @dev Implementation of {tryParseInt-string-uint256-uint256} that does not check bounds. Caller should make sure that
     * `begin <= end <= input.length`. Other inputs would result in undefined behavior.
     */
    function _tryParseIntUncheckedBounds(
        string memory input,
        uint256 begin,
        uint256 end
    ) private pure returns (bool success, int256 value) {
        bytes memory buffer = bytes(input);

        // Check presence of a negative sign.
        bytes1 sign = begin == end ? bytes1(0) : bytes1(_unsafeReadBytesOffset(buffer, begin)); // don't do out-of-bound (possibly unsafe) read if sub-string is empty
        bool positiveSign = sign == bytes1("+");
        bool negativeSign = sign == bytes1("-");
        uint256 offset = (positiveSign || negativeSign).toUint();

        (bool absSuccess, uint256 absValue) = tryParseUint(input, begin + offset, end);

        if (absSuccess && absValue < ABS_MIN_INT256) {
            return (true, negativeSign ? -int256(absValue) : int256(absValue));
        } else if (absSuccess && negativeSign && absValue == ABS_MIN_INT256) {
            return (true, type(int256).min);
        } else return (false, 0);
    }

    /**
     * @dev Parse a hexadecimal string (with or without "0x" prefix), and returns the value as a `uint256`.
     *
     * Requirements:
     * - The string must be formatted as `(0x)?[0-9a-fA-F]*`
     * - The result must fit in an `uint256` type.
     */
    function parseHexUint(string memory input) internal pure returns (uint256) {
        return parseHexUint(input, 0, bytes(input).length);
    }

    /**
     * @dev Variant of {parseHexUint-string} that parses a substring of `input` located between position `begin` (included) and
     * `end` (excluded).
     *
     * Requirements:
     * - The substring must be formatted as `(0x)?[0-9a-fA-F]*`
     * - The result must fit in an `uint256` type.
     */
    function parseHexUint(string memory input, uint256 begin, uint256 end) internal pure returns (uint256) {
        (bool success, uint256 value) = tryParseHexUint(input, begin, end);
        if (!success) revert StringsInvalidChar();
        return value;
    }

    /**
     * @dev Variant of {parseHexUint-string} that returns false if the parsing fails because of an invalid character.
     *
     * NOTE: This function will revert if the result does not fit in a `uint256`.
     */
    function tryParseHexUint(string memory input) internal pure returns (bool success, uint256 value) {
        return _tryParseHexUintUncheckedBounds(input, 0, bytes(input).length);
    }

    /**
     * @dev Variant of {parseHexUint-string-uint256-uint256} that returns false if the parsing fails because of an
     * invalid character.
     *
     * NOTE: This function will revert if the result does not fit in a `uint256`.
     */
    function tryParseHexUint(
        string memory input,
        uint256 begin,
        uint256 end
    ) internal pure returns (bool success, uint256 value) {
        if (end > bytes(input).length || begin > end) return (false, 0);
        return _tryParseHexUintUncheckedBounds(input, begin, end);
    }

    /**
     * @dev Implementation of {tryParseHexUint-string-uint256-uint256} that does not check bounds. Caller should make sure that
     * `begin <= end <= input.length`. Other inputs would result in undefined behavior.
     */
    function _tryParseHexUintUncheckedBounds(
        string memory input,
        uint256 begin,
        uint256 end
    ) private pure returns (bool success, uint256 value) {
        bytes memory buffer = bytes(input);

        // skip 0x prefix if present
        bool hasPrefix = (end > begin + 1) && bytes2(_unsafeReadBytesOffset(buffer, begin)) == bytes2("0x"); // don't do out-of-bound (possibly unsafe) read if sub-string is empty
        uint256 offset = hasPrefix.toUint() * 2;

        uint256 result = 0;
        for (uint256 i = begin + offset; i < end; ++i) {
            uint8 chr = _tryParseChr(bytes1(_unsafeReadBytesOffset(buffer, i)));
            if (chr > 15) return (false, 0);
            result *= 16;
            unchecked {
                // Multiplying by 16 is equivalent to a shift of 4 bits (with additional overflow check).
                // This guarantees that adding a value < 16 will not cause an overflow, hence the unchecked.
                result += chr;
            }
        }
        return (true, result);
    }

    /**
     * @dev Parse a hexadecimal string (with or without "0x" prefix), and returns the value as an `address`.
     *
     * Requirements:
     * - The string must be formatted as `(0x)?[0-9a-fA-F]{40}`
     */
    function parseAddress(string memory input) internal pure returns (address) {
        return parseAddress(input, 0, bytes(input).length);
    }

    /**
     * @dev Variant of {parseAddress-string} that parses a substring of `input` located between position `begin` (included) and
     * `end` (excluded).
     *
     * Requirements:
     * - The substring must be formatted as `(0x)?[0-9a-fA-F]{40}`
     */
    function parseAddress(string memory input, uint256 begin, uint256 end) internal pure returns (address) {
        (bool success, address value) = tryParseAddress(input, begin, end);
        if (!success) revert StringsInvalidAddressFormat();
        return value;
    }

    /**
     * @dev Variant of {parseAddress-string} that returns false if the parsing fails because the input is not a properly
     * formatted address. See {parseAddress-string} requirements.
     */
    function tryParseAddress(string memory input) internal pure returns (bool success, address value) {
        return tryParseAddress(input, 0, bytes(input).length);
    }

    /**
     * @dev Variant of {parseAddress-string-uint256-uint256} that returns false if the parsing fails because input is not a properly
     * formatted address. See {parseAddress-string-uint256-uint256} requirements.
     */
    function tryParseAddress(
        string memory input,
        uint256 begin,
        uint256 end
    ) internal pure returns (bool success, address value) {
        if (end > bytes(input).length || begin > end) return (false, address(0));

        bool hasPrefix = (end > begin + 1) && bytes2(_unsafeReadBytesOffset(bytes(input), begin)) == bytes2("0x"); // don't do out-of-bound (possibly unsafe) read if sub-string is empty
        uint256 expectedLength = 40 + hasPrefix.toUint() * 2;

        // check that input is the correct length
        if (end - begin == expectedLength) {
            // length guarantees that this does not overflow, and value is at most type(uint160).max
            (bool s, uint256 v) = _tryParseHexUintUncheckedBounds(input, begin, end);
            return (s, address(uint160(v)));
        } else {
            return (false, address(0));
        }
    }

    function _tryParseChr(bytes1 chr) private pure returns (uint8) {
        uint8 value = uint8(chr);

        // Try to parse `chr`:
        // - Case 1: [0-9]
        // - Case 2: [a-f]
        // - Case 3: [A-F]
        // - otherwise not supported
        unchecked {
            if (value > 47 && value < 58) value -= 48;
            else if (value > 96 && value < 103) value -= 87;
            else if (value > 64 && value < 71) value -= 55;
            else return type(uint8).max;
        }

        return value;
    }

    /**
     * @dev Escape special characters in JSON strings. This can be useful to prevent JSON injection in NFT metadata.
     *
     * WARNING: This function should only be used in double quoted JSON strings. Single quotes are not escaped.
     *
     * NOTE: This function escapes backslashes (including those in \uXXXX sequences) and the characters in ranges
     * defined in section 2.5 of RFC-4627 (U+0000 to U+001F, U+0022 and U+005C). All control characters in U+0000
     * to U+001F are escaped (\b, \t, \n, \f, \r use short form; others use \u00XX). ECMAScript's `JSON.parse` does
     * recover escaped unicode characters that are not in this range, but other tooling may provide different results.
     */
    function escapeJSON(string memory input) internal pure returns (string memory) {
        bytes memory buffer = bytes(input);

        // Put output at the FMP. Memory will be reserved later when we figure out the actual length of the escaped
        // string. All write are done using _unsafeWriteBytesOffset, which avoid the (expensive) length checks for
        // each character written.
        bytes memory output;
        assembly ("memory-safe") {
            output := mload(0x40)
        }
        uint256 outputLength = 0;

        for (uint256 i = 0; i < buffer.length; ++i) {
            uint8 char = uint8(bytes1(_unsafeReadBytesOffset(buffer, i)));
            if (((SPECIAL_CHARS_LOOKUP & (1 << char)) != 0)) {
                _unsafeWriteBytesOffset(output, outputLength++, "\\");
                if (char == 0x08) _unsafeWriteBytesOffset(output, outputLength++, "b");
                else if (char == 0x09) _unsafeWriteBytesOffset(output, outputLength++, "t");
                else if (char == 0x0a) _unsafeWriteBytesOffset(output, outputLength++, "n");
                else if (char == 0x0c) _unsafeWriteBytesOffset(output, outputLength++, "f");
                else if (char == 0x0d) _unsafeWriteBytesOffset(output, outputLength++, "r");
                else if (char == 0x5c) _unsafeWriteBytesOffset(output, outputLength++, "\\");
                else if (char == 0x22) {
                    // solhint-disable-next-line quotes
                    _unsafeWriteBytesOffset(output, outputLength++, '"');
                } else {
                    // U+0000 to U+001F without short form: output \u00XX
                    _unsafeWriteBytesOffset(output, outputLength++, "u");
                    _unsafeWriteBytesOffset(output, outputLength++, "0");
                    _unsafeWriteBytesOffset(output, outputLength++, "0");
                    _unsafeWriteBytesOffset(output, outputLength++, HEX_DIGITS[char >> 4]);
                    _unsafeWriteBytesOffset(output, outputLength++, HEX_DIGITS[char & 0x0f]);
                }
            } else {
                _unsafeWriteBytesOffset(output, outputLength++, bytes1(char));
            }
        }
        // write the actual length and reserve memory
        assembly ("memory-safe") {
            mstore(output, outputLength)
            mstore(0x40, add(output, add(outputLength, 0x20)))
        }

        return string(output);
    }

    /**
     * @dev Reads a bytes32 from a bytes array without bounds checking.
     *
     * NOTE: making this function internal would mean it could be used with memory unsafe offset, and marking the
     * assembly block as such would prevent some optimizations.
     */
    function _unsafeReadBytesOffset(bytes memory buffer, uint256 offset) private pure returns (bytes32 value) {
        // This is not memory safe in the general case, but all calls to this private function are within bounds.
        assembly ("memory-safe") {
            value := mload(add(add(buffer, 0x20), offset))
        }
    }

    /**
     * @dev Write a bytes1 to a bytes array without bounds checking.
     *
     * NOTE: making this function internal would mean it could be used with memory unsafe offset, and marking the
     * assembly block as such would prevent some optimizations.
     */
    function _unsafeWriteBytesOffset(bytes memory buffer, uint256 offset, bytes1 value) private pure {
        // This is not memory safe in the general case, but all calls to this private function are within bounds.
        assembly ("memory-safe") {
            mstore8(add(add(buffer, 0x20), offset), shr(248, value))
        }
    }
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/interfaces/IERC20.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.4.0) (interfaces/IERC20.sol)

pragma solidity >=0.4.16;

import {IERC20} from "../token/ERC20/IERC20.sol";



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/interfaces/IERC165.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.4.0) (interfaces/IERC165.sol)

pragma solidity >=0.4.16;

import {IERC165} from "../utils/introspection/IERC165.sol";



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/utils/math/Math.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.6.0) (utils/math/Math.sol)

pragma solidity ^0.8.20;

import {Panic} from "../Panic.sol";
import {SafeCast} from "./SafeCast.sol";

/**
 * @dev Standard math utilities missing in the Solidity language.
 */
library Math {
    enum Rounding {
        Floor, // Toward negative infinity
        Ceil, // Toward positive infinity
        Trunc, // Toward zero
        Expand // Away from zero
    }

    /**
     * @dev Return the 512-bit addition of two uint256.
     *
     * The result is stored in two 256 variables such that sum = high * 2²⁵⁶ + low.
     */
    function add512(uint256 a, uint256 b) internal pure returns (uint256 high, uint256 low) {
        assembly ("memory-safe") {
            low := add(a, b)
            high := lt(low, a)
        }
    }

    /**
     * @dev Return the 512-bit multiplication of two uint256.
     *
     * The result is stored in two 256 variables such that product = high * 2²⁵⁶ + low.
     */
    function mul512(uint256 a, uint256 b) internal pure returns (uint256 high, uint256 low) {
        // 512-bit multiply [high low] = x * y. Compute the product mod 2²⁵⁶ and mod 2²⁵⁶ - 1, then use
        // the Chinese Remainder Theorem to reconstruct the 512 bit result. The result is stored in two 256
        // variables such that product = high * 2²⁵⁶ + low.
        assembly ("memory-safe") {
            let mm := mulmod(a, b, not(0))
            low := mul(a, b)
            high := sub(sub(mm, low), lt(mm, low))
        }
    }

    /**
     * @dev Returns the addition of two unsigned integers, with a success flag (no overflow).
     */
    function tryAdd(uint256 a, uint256 b) internal pure returns (bool success, uint256 result) {
        unchecked {
            uint256 c = a + b;
            success = c >= a;
            result = c * SafeCast.toUint(success);
        }
    }

    /**
     * @dev Returns the subtraction of two unsigned integers, with a success flag (no overflow).
     */
    function trySub(uint256 a, uint256 b) internal pure returns (bool success, uint256 result) {
        unchecked {
            uint256 c = a - b;
            success = c <= a;
            result = c * SafeCast.toUint(success);
        }
    }

    /**
     * @dev Returns the multiplication of two unsigned integers, with a success flag (no overflow).
     */
    function tryMul(uint256 a, uint256 b) internal pure returns (bool success, uint256 result) {
        unchecked {
            uint256 c = a * b;
            assembly ("memory-safe") {
                // Only true when the multiplication doesn't overflow
                // (c / a == b) || (a == 0)
                success := or(eq(div(c, a), b), iszero(a))
            }
            // equivalent to: success ? c : 0
            result = c * SafeCast.toUint(success);
        }
    }

    /**
     * @dev Returns the division of two unsigned integers, with a success flag (no division by zero).
     */
    function tryDiv(uint256 a, uint256 b) internal pure returns (bool success, uint256 result) {
        unchecked {
            success = b > 0;
            assembly ("memory-safe") {
                // The `DIV` opcode returns zero when the denominator is 0.
                result := div(a, b)
            }
        }
    }

    /**
     * @dev Returns the remainder of dividing two unsigned integers, with a success flag (no division by zero).
     */
    function tryMod(uint256 a, uint256 b) internal pure returns (bool success, uint256 result) {
        unchecked {
            success = b > 0;
            assembly ("memory-safe") {
                // The `MOD` opcode returns zero when the denominator is 0.
                result := mod(a, b)
            }
        }
    }

    /**
     * @dev Unsigned saturating addition, bounds to `2²⁵⁶ - 1` instead of overflowing.
     */
    function saturatingAdd(uint256 a, uint256 b) internal pure returns (uint256) {
        (bool success, uint256 result) = tryAdd(a, b);
        return ternary(success, result, type(uint256).max);
    }

    /**
     * @dev Unsigned saturating subtraction, bounds to zero instead of overflowing.
     */
    function saturatingSub(uint256 a, uint256 b) internal pure returns (uint256) {
        (, uint256 result) = trySub(a, b);
        return result;
    }

    /**
     * @dev Unsigned saturating multiplication, bounds to `2²⁵⁶ - 1` instead of overflowing.
     */
    function saturatingMul(uint256 a, uint256 b) internal pure returns (uint256) {
        (bool success, uint256 result) = tryMul(a, b);
        return ternary(success, result, type(uint256).max);
    }

    /**
     * @dev Branchless ternary evaluation for `condition ? a : b`. Gas costs are constant.
     *
     * IMPORTANT: This function may reduce bytecode size and consume less gas when used standalone.
     * However, the compiler may optimize Solidity ternary operations (i.e. `condition ? a : b`) to only compute
     * one branch when needed, making this function more expensive.
     */
    function ternary(bool condition, uint256 a, uint256 b) internal pure returns (uint256) {
        unchecked {
            // branchless ternary works because:
            // b ^ (a ^ b) == a
            // b ^ 0 == b
            return b ^ ((a ^ b) * SafeCast.toUint(condition));
        }
    }

    /**
     * @dev Returns the largest of two numbers.
     */
    function max(uint256 a, uint256 b) internal pure returns (uint256) {
        return ternary(a > b, a, b);
    }

    /**
     * @dev Returns the smallest of two numbers.
     */
    function min(uint256 a, uint256 b) internal pure returns (uint256) {
        return ternary(a < b, a, b);
    }

    /**
     * @dev Returns the average of two numbers. The result is rounded towards
     * zero.
     */
    function average(uint256 a, uint256 b) internal pure returns (uint256) {
        unchecked {
            // (a + b) / 2 can overflow.
            return (a & b) + (a ^ b) / 2;
        }
    }

    /**
     * @dev Returns the ceiling of the division of two numbers.
     *
     * This differs from standard division with `/` in that it rounds towards infinity instead
     * of rounding towards zero.
     */
    function ceilDiv(uint256 a, uint256 b) internal pure returns (uint256) {
        if (b == 0) {
            // Guarantee the same behavior as in a regular Solidity division.
            Panic.panic(Panic.DIVISION_BY_ZERO);
        }

        // The following calculation ensures accurate ceiling division without overflow.
        // Since a is non-zero, (a - 1) / b will not overflow.
        // The largest possible result occurs when (a - 1) / b is type(uint256).max,
        // but the largest value we can obtain is type(uint256).max - 1, which happens
        // when a = type(uint256).max and b = 1.
        unchecked {
            return SafeCast.toUint(a > 0) * ((a - 1) / b + 1);
        }
    }

    /**
     * @dev Calculates floor(x * y / denominator) with full precision. Throws if result overflows a uint256 or
     * denominator == 0.
     *
     * Original credit to Remco Bloemen under MIT license (https://xn--2-umb.com/21/muldiv) with further edits by
     * Uniswap Labs also under MIT license.
     */
    function mulDiv(uint256 x, uint256 y, uint256 denominator) internal pure returns (uint256 result) {
        unchecked {
            (uint256 high, uint256 low) = mul512(x, y);

            // Handle non-overflow cases, 256 by 256 division.
            if (high == 0) {
                // Solidity will revert if denominator == 0, unlike the div opcode on its own.
                // The surrounding unchecked block does not change this fact.
                // See https://docs.soliditylang.org/en/latest/control-structures.html#checked-or-unchecked-arithmetic.
                return low / denominator;
            }

            // Make sure the result is less than 2²⁵⁶. Also prevents denominator == 0.
            if (denominator <= high) {
                Panic.panic(ternary(denominator == 0, Panic.DIVISION_BY_ZERO, Panic.UNDER_OVERFLOW));
            }

            ///////////////////////////////////////////////
            // 512 by 256 division.
            ///////////////////////////////////////////////

            // Make division exact by subtracting the remainder from [high low].
            uint256 remainder;
            assembly ("memory-safe") {
                // Compute remainder using mulmod.
                remainder := mulmod(x, y, denominator)

                // Subtract 256 bit number from 512 bit number.
                high := sub(high, gt(remainder, low))
                low := sub(low, remainder)
            }

            // Factor powers of two out of denominator and compute largest power of two divisor of denominator.
            // Always >= 1. See https://cs.stackexchange.com/q/138556/92363.

            uint256 twos = denominator & (0 - denominator);
            assembly ("memory-safe") {
                // Divide denominator by twos.
                denominator := div(denominator, twos)

                // Divide [high low] by twos.
                low := div(low, twos)

                // Flip twos such that it is 2²⁵⁶ / twos. If twos is zero, then it becomes one.
                twos := add(div(sub(0, twos), twos), 1)
            }

            // Shift in bits from high into low.
            low |= high * twos;

            // Invert denominator mod 2²⁵⁶. Now that denominator is an odd number, it has an inverse modulo 2²⁵⁶ such
            // that denominator * inv ≡ 1 mod 2²⁵⁶. Compute the inverse by starting with a seed that is correct for
            // four bits. That is, denominator * inv ≡ 1 mod 2⁴.
            uint256 inverse = (3 * denominator) ^ 2;

            // Use the Newton-Raphson iteration to improve the precision. Thanks to Hensel's lifting lemma, this also
            // works in modular arithmetic, doubling the correct bits in each step.
            inverse *= 2 - denominator * inverse; // inverse mod 2⁸
            inverse *= 2 - denominator * inverse; // inverse mod 2¹⁶
            inverse *= 2 - denominator * inverse; // inverse mod 2³²
            inverse *= 2 - denominator * inverse; // inverse mod 2⁶⁴
            inverse *= 2 - denominator * inverse; // inverse mod 2¹²⁸
            inverse *= 2 - denominator * inverse; // inverse mod 2²⁵⁶

            // Because the division is now exact we can divide by multiplying with the modular inverse of denominator.
            // This will give us the correct result modulo 2²⁵⁶. Since the preconditions guarantee that the outcome is
            // less than 2²⁵⁶, this is the final result. We don't need to compute the high bits of the result and high
            // is no longer required.
            result = low * inverse;
            return result;
        }
    }

    /**
     * @dev Calculates x * y / denominator with full precision, following the selected rounding direction.
     */
    function mulDiv(uint256 x, uint256 y, uint256 denominator, Rounding rounding) internal pure returns (uint256) {
        return mulDiv(x, y, denominator) + SafeCast.toUint(unsignedRoundsUp(rounding) && mulmod(x, y, denominator) > 0);
    }

    /**
     * @dev Calculates floor(x * y >> n) with full precision. Throws if result overflows a uint256.
     */
    function mulShr(uint256 x, uint256 y, uint8 n) internal pure returns (uint256 result) {
        unchecked {
            (uint256 high, uint256 low) = mul512(x, y);
            if (high >= 1 << n) {
                Panic.panic(Panic.UNDER_OVERFLOW);
            }
            return (high << (256 - n)) | (low >> n);
        }
    }

    /**
     * @dev Calculates x * y >> n with full precision, following the selected rounding direction.
     */
    function mulShr(uint256 x, uint256 y, uint8 n, Rounding rounding) internal pure returns (uint256) {
        return mulShr(x, y, n) + SafeCast.toUint(unsignedRoundsUp(rounding) && mulmod(x, y, 1 << n) > 0);
    }

    /**
     * @dev Calculate the modular multiplicative inverse of a number in Z/nZ.
     *
     * If n is a prime, then Z/nZ is a field. In that case all elements are inversible, except 0.
     * If n is not a prime, then Z/nZ is not a field, and some elements might not be inversible.
     *
     * If the input value is not inversible, 0 is returned.
     *
     * NOTE: If you know for sure that n is (big) a prime, it may be cheaper to use Fermat's little theorem and get the
     * inverse using `Math.modExp(a, n - 2, n)`. See {invModPrime}.
     */
    function invMod(uint256 a, uint256 n) internal pure returns (uint256) {
        unchecked {
            if (n == 0) return 0;

            // The inverse modulo is calculated using the Extended Euclidean Algorithm (iterative version)
            // Used to compute integers x and y such that: ax + ny = gcd(a, n).
            // When the gcd is 1, then the inverse of a modulo n exists and it's x.
            // ax + ny = 1
            // ax = 1 + (-y)n
            // ax ≡ 1 (mod n) # x is the inverse of a modulo n

            // If the remainder is 0 the gcd is n right away.
            uint256 remainder = a % n;
            uint256 gcd = n;

            // Therefore the initial coefficients are:
            // ax + ny = gcd(a, n) = n
            // 0a + 1n = n
            int256 x = 0;
            int256 y = 1;

            while (remainder != 0) {
                uint256 quotient = gcd / remainder;

                (gcd, remainder) = (
                    // The old remainder is the next gcd to try.
                    remainder,
                    // Compute the next remainder.
                    // Can't overflow given that (a % gcd) * (gcd // (a % gcd)) <= gcd
                    // where gcd is at most n (capped to type(uint256).max)
                    gcd - remainder * quotient
                );

                (x, y) = (
                    // Increment the coefficient of a.
                    y,
                    // Decrement the coefficient of n.
                    // Can overflow, but the result is casted to uint256 so that the
                    // next value of y is "wrapped around" to a value between 0 and n - 1.
                    x - y * int256(quotient)
                );
            }

            if (gcd != 1) return 0; // No inverse exists.
            return ternary(x < 0, n - uint256(-x), uint256(x)); // Wrap the result if it's negative.
        }
    }

    /**
     * @dev Variant of {invMod}. More efficient, but only works if `p` is known to be a prime greater than `2`.
     *
     * From https://en.wikipedia.org/wiki/Fermat%27s_little_theorem[Fermat's little theorem], we know that if p is
     * prime, then `a**(p-1) ≡ 1 mod p`. As a consequence, we have `a * a**(p-2) ≡ 1 mod p`, which means that
     * `a**(p-2)` is the modular multiplicative inverse of a in Fp.
     *
     * NOTE: this function does NOT check that `p` is a prime greater than `2`.
     */
    function invModPrime(uint256 a, uint256 p) internal view returns (uint256) {
        unchecked {
            return Math.modExp(a, p - 2, p);
        }
    }

    /**
     * @dev Returns the modular exponentiation of the specified base, exponent and modulus (b ** e % m)
     *
     * Requirements:
     * - modulus can't be zero
     * - underlying staticcall to precompile must succeed
     *
     * IMPORTANT: The result is only valid if the underlying call succeeds. When using this function, make
     * sure the chain you're using it on supports the precompiled contract for modular exponentiation
     * at address 0x05 as specified in https://eips.ethereum.org/EIPS/eip-198[EIP-198]. Otherwise,
     * the underlying function will succeed given the lack of a revert, but the result may be incorrectly
     * interpreted as 0.
     */
    function modExp(uint256 b, uint256 e, uint256 m) internal view returns (uint256) {
        (bool success, uint256 result) = tryModExp(b, e, m);
        if (!success) {
            Panic.panic(Panic.DIVISION_BY_ZERO);
        }
        return result;
    }

    /**
     * @dev Returns the modular exponentiation of the specified base, exponent and modulus (b ** e % m).
     * It includes a success flag indicating if the operation succeeded. Operation will be marked as failed if trying
     * to operate modulo 0 or if the underlying precompile reverted.
     *
     * IMPORTANT: The result is only valid if the success flag is true. When using this function, make sure the chain
     * you're using it on supports the precompiled contract for modular exponentiation at address 0x05 as specified in
     * https://eips.ethereum.org/EIPS/eip-198[EIP-198]. Otherwise, the underlying function will succeed given the lack
     * of a revert, but the result may be incorrectly interpreted as 0.
     */
    function tryModExp(uint256 b, uint256 e, uint256 m) internal view returns (bool success, uint256 result) {
        if (m == 0) return (false, 0);
        assembly ("memory-safe") {
            let ptr := mload(0x40)
            // | Offset    | Content    | Content (Hex)                                                      |
            // |-----------|------------|--------------------------------------------------------------------|
            // | 0x00:0x1f | size of b  | 0x0000000000000000000000000000000000000000000000000000000000000020 |
            // | 0x20:0x3f | size of e  | 0x0000000000000000000000000000000000000000000000000000000000000020 |
            // | 0x40:0x5f | size of m  | 0x0000000000000000000000000000000000000000000000000000000000000020 |
            // | 0x60:0x7f | value of b | 0x<.............................................................b> |
            // | 0x80:0x9f | value of e | 0x<.............................................................e> |
            // | 0xa0:0xbf | value of m | 0x<.............................................................m> |
            mstore(ptr, 0x20)
            mstore(add(ptr, 0x20), 0x20)
            mstore(add(ptr, 0x40), 0x20)
            mstore(add(ptr, 0x60), b)
            mstore(add(ptr, 0x80), e)
            mstore(add(ptr, 0xa0), m)

            // Given the result < m, it's guaranteed to fit in 32 bytes,
            // so we can use the memory scratch space located at offset 0.
            success := staticcall(gas(), 0x05, ptr, 0xc0, 0x00, 0x20)
            result := mload(0x00)
        }
    }

    /**
     * @dev Variant of {modExp} that supports inputs of arbitrary length.
     */
    function modExp(bytes memory b, bytes memory e, bytes memory m) internal view returns (bytes memory) {
        (bool success, bytes memory result) = tryModExp(b, e, m);
        if (!success) {
            Panic.panic(Panic.DIVISION_BY_ZERO);
        }
        return result;
    }

    /**
     * @dev Variant of {tryModExp} that supports inputs of arbitrary length.
     */
    function tryModExp(
        bytes memory b,
        bytes memory e,
        bytes memory m
    ) internal view returns (bool success, bytes memory result) {
        if (_zeroBytes(m)) return (false, new bytes(0));

        uint256 mLen = m.length;

        // Encode call args in result and move the free memory pointer
        result = abi.encodePacked(b.length, e.length, mLen, b, e, m);

        assembly ("memory-safe") {
            let dataPtr := add(result, 0x20)
            // Write result on top of args to avoid allocating extra memory.
            success := staticcall(gas(), 0x05, dataPtr, mload(result), dataPtr, mLen)
            // Overwrite the length.
            // result.length > returndatasize() is guaranteed because returndatasize() == m.length
            mstore(result, mLen)
            // Set the memory pointer after the returned data.
            mstore(0x40, add(dataPtr, mLen))
        }
    }

    /**
     * @dev Returns whether the provided byte array is zero.
     */
    function _zeroBytes(bytes memory buffer) private pure returns (bool) {
        uint256 chunk;
        for (uint256 i = 0; i < buffer.length; i += 0x20) {
            // See _unsafeReadBytesOffset from utils/Bytes.sol
            assembly ("memory-safe") {
                chunk := mload(add(add(buffer, 0x20), i))
            }
            if (chunk >> (8 * saturatingSub(i + 0x20, buffer.length)) != 0) {
                return false;
            }
        }
        return true;
    }

    /**
     * @dev Returns the square root of a number. If the number is not a perfect square, the value is rounded
     * towards zero.
     *
     * This method is based on Newton's method for computing square roots; the algorithm is restricted to only
     * using integer operations.
     */
    function sqrt(uint256 a) internal pure returns (uint256) {
        unchecked {
            // Take care of easy edge cases when a == 0 or a == 1
            if (a <= 1) {
                return a;
            }

            // In this function, we use Newton's method to get a root of `f(x) := x² - a`. It involves building a
            // sequence x_n that converges toward sqrt(a). For each iteration x_n, we also define the error between
            // the current value as `ε_n = | x_n - sqrt(a) |`.
            //
            // For our first estimation, we consider `e` the smallest power of 2 which is bigger than the square root
            // of the target. (i.e. `2**(e-1) ≤ sqrt(a) < 2**e`). We know that `e ≤ 128` because `(2¹²⁸)² = 2²⁵⁶` is
            // bigger than any uint256.
            //
            // By noticing that
            // `2**(e-1) ≤ sqrt(a) < 2**e → (2**(e-1))² ≤ a < (2**e)² → 2**(2*e-2) ≤ a < 2**(2*e)`
            // we can deduce that `e - 1` is `log2(a) / 2`. We can thus compute `x_n = 2**(e-1)` using a method similar
            // to the msb function.
            uint256 aa = a;
            uint256 xn = 1;

            if (aa >= (1 << 128)) {
                aa >>= 128;
                xn <<= 64;
            }
            if (aa >= (1 << 64)) {
                aa >>= 64;
                xn <<= 32;
            }
            if (aa >= (1 << 32)) {
                aa >>= 32;
                xn <<= 16;
            }
            if (aa >= (1 << 16)) {
                aa >>= 16;
                xn <<= 8;
            }
            if (aa >= (1 << 8)) {
                aa >>= 8;
                xn <<= 4;
            }
            if (aa >= (1 << 4)) {
                aa >>= 4;
                xn <<= 2;
            }
            if (aa >= (1 << 2)) {
                xn <<= 1;
            }

            // We now have x_n such that `x_n = 2**(e-1) ≤ sqrt(a) < 2**e = 2 * x_n`. This implies ε_n ≤ 2**(e-1).
            //
            // We can refine our estimation by noticing that the middle of that interval minimizes the error.
            // If we move x_n to equal 2**(e-1) + 2**(e-2), then we reduce the error to ε_n ≤ 2**(e-2).
            // This is going to be our x_0 (and ε_0)
            xn = (3 * xn) >> 1; // ε_0 := | x_0 - sqrt(a) | ≤ 2**(e-2)

            // From here, Newton's method give us:
            // x_{n+1} = (x_n + a / x_n) / 2
            //
            // One should note that:
            // x_{n+1}² - a = ((x_n + a / x_n) / 2)² - a
            //              = ((x_n² + a) / (2 * x_n))² - a
            //              = (x_n⁴ + 2 * a * x_n² + a²) / (4 * x_n²) - a
            //              = (x_n⁴ + 2 * a * x_n² + a² - 4 * a * x_n²) / (4 * x_n²)
            //              = (x_n⁴ - 2 * a * x_n² + a²) / (4 * x_n²)
            //              = (x_n² - a)² / (2 * x_n)²
            //              = ((x_n² - a) / (2 * x_n))²
            //              ≥ 0
            // Which proves that for all n ≥ 1, sqrt(a) ≤ x_n
            //
            // This gives us the proof of quadratic convergence of the sequence:
            // ε_{n+1} = | x_{n+1} - sqrt(a) |
            //         = | (x_n + a / x_n) / 2 - sqrt(a) |
            //         = | (x_n² + a - 2*x_n*sqrt(a)) / (2 * x_n) |
            //         = | (x_n - sqrt(a))² / (2 * x_n) |
            //         = | ε_n² / (2 * x_n) |
            //         = ε_n² / | (2 * x_n) |
            //
            // For the first iteration, we have a special case where x_0 is known:
            // ε_1 = ε_0² / | (2 * x_0) |
            //     ≤ (2**(e-2))² / (2 * (2**(e-1) + 2**(e-2)))
            //     ≤ 2**(2*e-4) / (3 * 2**(e-1))
            //     ≤ 2**(e-3) / 3
            //     ≤ 2**(e-3-log2(3))
            //     ≤ 2**(e-4.5)
            //
            // For the following iterations, we use the fact that, 2**(e-1) ≤ sqrt(a) ≤ x_n:
            // ε_{n+1} = ε_n² / | (2 * x_n) |
            //         ≤ (2**(e-k))² / (2 * 2**(e-1))
            //         ≤ 2**(2*e-2*k) / 2**e
            //         ≤ 2**(e-2*k)
            xn = (xn + a / xn) >> 1; // ε_1 := | x_1 - sqrt(a) | ≤ 2**(e-4.5)  -- special case, see above
            xn = (xn + a / xn) >> 1; // ε_2 := | x_2 - sqrt(a) | ≤ 2**(e-9)    -- general case with k = 4.5
            xn = (xn + a / xn) >> 1; // ε_3 := | x_3 - sqrt(a) | ≤ 2**(e-18)   -- general case with k = 9
            xn = (xn + a / xn) >> 1; // ε_4 := | x_4 - sqrt(a) | ≤ 2**(e-36)   -- general case with k = 18
            xn = (xn + a / xn) >> 1; // ε_5 := | x_5 - sqrt(a) | ≤ 2**(e-72)   -- general case with k = 36
            xn = (xn + a / xn) >> 1; // ε_6 := | x_6 - sqrt(a) | ≤ 2**(e-144)  -- general case with k = 72

            // Because e ≤ 128 (as discussed during the first estimation phase), we know have reached a precision
            // ε_6 ≤ 2**(e-144) < 1. Given we're operating on integers, then we can ensure that xn is now either
            // sqrt(a) or sqrt(a) + 1.
            return xn - SafeCast.toUint(xn > a / xn);
        }
    }

    /**
     * @dev Calculates sqrt(a), following the selected rounding direction.
     */
    function sqrt(uint256 a, Rounding rounding) internal pure returns (uint256) {
        unchecked {
            uint256 result = sqrt(a);
            return result + SafeCast.toUint(unsignedRoundsUp(rounding) && result * result < a);
        }
    }

    /**
     * @dev Return the log in base 2 of a positive value rounded towards zero.
     * Returns 0 if given 0.
     */
    function log2(uint256 x) internal pure returns (uint256 r) {
        // If value has upper 128 bits set, log2 result is at least 128
        r = SafeCast.toUint(x > 0xffffffffffffffffffffffffffffffff) << 7;
        // If upper 64 bits of 128-bit half set, add 64 to result
        r |= SafeCast.toUint((x >> r) > 0xffffffffffffffff) << 6;
        // If upper 32 bits of 64-bit half set, add 32 to result
        r |= SafeCast.toUint((x >> r) > 0xffffffff) << 5;
        // If upper 16 bits of 32-bit half set, add 16 to result
        r |= SafeCast.toUint((x >> r) > 0xffff) << 4;
        // If upper 8 bits of 16-bit half set, add 8 to result
        r |= SafeCast.toUint((x >> r) > 0xff) << 3;
        // If upper 4 bits of 8-bit half set, add 4 to result
        r |= SafeCast.toUint((x >> r) > 0xf) << 2;

        // Shifts value right by the current result and use it as an index into this lookup table:
        //
        // | x (4 bits) |  index  | table[index] = MSB position |
        // |------------|---------|-----------------------------|
        // |    0000    |    0    |        table[0] = 0         |
        // |    0001    |    1    |        table[1] = 0         |
        // |    0010    |    2    |        table[2] = 1         |
        // |    0011    |    3    |        table[3] = 1         |
        // |    0100    |    4    |        table[4] = 2         |
        // |    0101    |    5    |        table[5] = 2         |
        // |    0110    |    6    |        table[6] = 2         |
        // |    0111    |    7    |        table[7] = 2         |
        // |    1000    |    8    |        table[8] = 3         |
        // |    1001    |    9    |        table[9] = 3         |
        // |    1010    |   10    |        table[10] = 3        |
        // |    1011    |   11    |        table[11] = 3        |
        // |    1100    |   12    |        table[12] = 3        |
        // |    1101    |   13    |        table[13] = 3        |
        // |    1110    |   14    |        table[14] = 3        |
        // |    1111    |   15    |        table[15] = 3        |
        //
        // The lookup table is represented as a 32-byte value with the MSB positions for 0-15 in the first 16 bytes (most significant half).
        assembly ("memory-safe") {
            r := or(r, byte(shr(r, x), 0x0000010102020202030303030303030300000000000000000000000000000000))
        }
    }

    /**
     * @dev Return the log in base 2, following the selected rounding direction, of a positive value.
     * Returns 0 if given 0.
     */
    function log2(uint256 value, Rounding rounding) internal pure returns (uint256) {
        unchecked {
            uint256 result = log2(value);
            return result + SafeCast.toUint(unsignedRoundsUp(rounding) && 1 << result < value);
        }
    }

    /**
     * @dev Return the log in base 10 of a positive value rounded towards zero.
     * Returns 0 if given 0.
     */
    function log10(uint256 value) internal pure returns (uint256) {
        uint256 result = 0;
        unchecked {
            if (value >= 10 ** 64) {
                value /= 10 ** 64;
                result += 64;
            }
            if (value >= 10 ** 32) {
                value /= 10 ** 32;
                result += 32;
            }
            if (value >= 10 ** 16) {
                value /= 10 ** 16;
                result += 16;
            }
            if (value >= 10 ** 8) {
                value /= 10 ** 8;
                result += 8;
            }
            if (value >= 10 ** 4) {
                value /= 10 ** 4;
                result += 4;
            }
            if (value >= 10 ** 2) {
                value /= 10 ** 2;
                result += 2;
            }
            if (value >= 10 ** 1) {
                result += 1;
            }
        }
        return result;
    }

    /**
     * @dev Return the log in base 10, following the selected rounding direction, of a positive value.
     * Returns 0 if given 0.
     */
    function log10(uint256 value, Rounding rounding) internal pure returns (uint256) {
        unchecked {
            uint256 result = log10(value);
            return result + SafeCast.toUint(unsignedRoundsUp(rounding) && 10 ** result < value);
        }
    }

    /**
     * @dev Return the log in base 256 of a positive value rounded towards zero.
     * Returns 0 if given 0.
     *
     * Adding one to the result gives the number of pairs of hex symbols needed to represent `value` as a hex string.
     */
    function log256(uint256 x) internal pure returns (uint256 r) {
        // If value has upper 128 bits set, log2 result is at least 128
        r = SafeCast.toUint(x > 0xffffffffffffffffffffffffffffffff) << 7;
        // If upper 64 bits of 128-bit half set, add 64 to result
        r |= SafeCast.toUint((x >> r) > 0xffffffffffffffff) << 6;
        // If upper 32 bits of 64-bit half set, add 32 to result
        r |= SafeCast.toUint((x >> r) > 0xffffffff) << 5;
        // If upper 16 bits of 32-bit half set, add 16 to result
        r |= SafeCast.toUint((x >> r) > 0xffff) << 4;
        // Add 1 if upper 8 bits of 16-bit half set, and divide accumulated result by 8
        return (r >> 3) | SafeCast.toUint((x >> r) > 0xff);
    }

    /**
     * @dev Return the log in base 256, following the selected rounding direction, of a positive value.
     * Returns 0 if given 0.
     */
    function log256(uint256 value, Rounding rounding) internal pure returns (uint256) {
        unchecked {
            uint256 result = log256(value);
            return result + SafeCast.toUint(unsignedRoundsUp(rounding) && 1 << (result << 3) < value);
        }
    }

    /**
     * @dev Returns whether a provided rounding mode is considered rounding up for unsigned integers.
     */
    function unsignedRoundsUp(Rounding rounding) internal pure returns (bool) {
        return uint8(rounding) % 2 == 1;
    }

    /**
     * @dev Counts the number of leading zero bits in a uint256.
     */
    function clz(uint256 x) internal pure returns (uint256) {
        return ternary(x == 0, 256, 255 - log2(x));
    }
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/utils/math/SafeCast.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.6.0) (utils/math/SafeCast.sol)
// This file was procedurally generated from scripts/generate/templates/SafeCast.js.

pragma solidity ^0.8.20;

/**
 * @dev Wrappers over Solidity's uintXX/intXX/bool casting operators with added overflow
 * checks.
 *
 * Downcasting from uint256/int256 in Solidity does not revert on overflow. This can
 * easily result in undesired exploitation or bugs, since developers usually
 * assume that overflows raise errors. `SafeCast` restores this intuition by
 * reverting the transaction when such an operation overflows.
 *
 * Using this library instead of the unchecked operations eliminates an entire
 * class of bugs, so it's recommended to use it always.
 */
library SafeCast {
    /**
     * @dev Value doesn't fit in a uint of `bits` size.
     */
    error SafeCastOverflowedUintDowncast(uint8 bits, uint256 value);

    /**
     * @dev An int value doesn't fit in a uint of `bits` size.
     */
    error SafeCastOverflowedIntToUint(int256 value);

    /**
     * @dev Value doesn't fit in an int of `bits` size.
     */
    error SafeCastOverflowedIntDowncast(uint8 bits, int256 value);

    /**
     * @dev A uint value doesn't fit in an int of `bits` size.
     */
    error SafeCastOverflowedUintToInt(uint256 value);

    /**
     * @dev Returns the downcasted uint248 from uint256, reverting on
     * overflow (when the input is greater than largest uint248).
     *
     * Counterpart to Solidity's `uint248` operator.
     *
     * Requirements:
     *
     * - input must fit into 248 bits
     */
    function toUint248(uint256 value) internal pure returns (uint248) {
        if (value > type(uint248).max) {
            revert SafeCastOverflowedUintDowncast(248, value);
        }
        return uint248(value);
    }

    /**
     * @dev Returns the downcasted uint240 from uint256, reverting on
     * overflow (when the input is greater than largest uint240).
     *
     * Counterpart to Solidity's `uint240` operator.
     *
     * Requirements:
     *
     * - input must fit into 240 bits
     */
    function toUint240(uint256 value) internal pure returns (uint240) {
        if (value > type(uint240).max) {
            revert SafeCastOverflowedUintDowncast(240, value);
        }
        return uint240(value);
    }

    /**
     * @dev Returns the downcasted uint232 from uint256, reverting on
     * overflow (when the input is greater than largest uint232).
     *
     * Counterpart to Solidity's `uint232` operator.
     *
     * Requirements:
     *
     * - input must fit into 232 bits
     */
    function toUint232(uint256 value) internal pure returns (uint232) {
        if (value > type(uint232).max) {
            revert SafeCastOverflowedUintDowncast(232, value);
        }
        return uint232(value);
    }

    /**
     * @dev Returns the downcasted uint224 from uint256, reverting on
     * overflow (when the input is greater than largest uint224).
     *
     * Counterpart to Solidity's `uint224` operator.
     *
     * Requirements:
     *
     * - input must fit into 224 bits
     */
    function toUint224(uint256 value) internal pure returns (uint224) {
        if (value > type(uint224).max) {
            revert SafeCastOverflowedUintDowncast(224, value);
        }
        return uint224(value);
    }

    /**
     * @dev Returns the downcasted uint216 from uint256, reverting on
     * overflow (when the input is greater than largest uint216).
     *
     * Counterpart to Solidity's `uint216` operator.
     *
     * Requirements:
     *
     * - input must fit into 216 bits
     */
    function toUint216(uint256 value) internal pure returns (uint216) {
        if (value > type(uint216).max) {
            revert SafeCastOverflowedUintDowncast(216, value);
        }
        return uint216(value);
    }

    /**
     * @dev Returns the downcasted uint208 from uint256, reverting on
     * overflow (when the input is greater than largest uint208).
     *
     * Counterpart to Solidity's `uint208` operator.
     *
     * Requirements:
     *
     * - input must fit into 208 bits
     */
    function toUint208(uint256 value) internal pure returns (uint208) {
        if (value > type(uint208).max) {
            revert SafeCastOverflowedUintDowncast(208, value);
        }
        return uint208(value);
    }

    /**
     * @dev Returns the downcasted uint200 from uint256, reverting on
     * overflow (when the input is greater than largest uint200).
     *
     * Counterpart to Solidity's `uint200` operator.
     *
     * Requirements:
     *
     * - input must fit into 200 bits
     */
    function toUint200(uint256 value) internal pure returns (uint200) {
        if (value > type(uint200).max) {
            revert SafeCastOverflowedUintDowncast(200, value);
        }
        return uint200(value);
    }

    /**
     * @dev Returns the downcasted uint192 from uint256, reverting on
     * overflow (when the input is greater than largest uint192).
     *
     * Counterpart to Solidity's `uint192` operator.
     *
     * Requirements:
     *
     * - input must fit into 192 bits
     */
    function toUint192(uint256 value) internal pure returns (uint192) {
        if (value > type(uint192).max) {
            revert SafeCastOverflowedUintDowncast(192, value);
        }
        return uint192(value);
    }

    /**
     * @dev Returns the downcasted uint184 from uint256, reverting on
     * overflow (when the input is greater than largest uint184).
     *
     * Counterpart to Solidity's `uint184` operator.
     *
     * Requirements:
     *
     * - input must fit into 184 bits
     */
    function toUint184(uint256 value) internal pure returns (uint184) {
        if (value > type(uint184).max) {
            revert SafeCastOverflowedUintDowncast(184, value);
        }
        return uint184(value);
    }

    /**
     * @dev Returns the downcasted uint176 from uint256, reverting on
     * overflow (when the input is greater than largest uint176).
     *
     * Counterpart to Solidity's `uint176` operator.
     *
     * Requirements:
     *
     * - input must fit into 176 bits
     */
    function toUint176(uint256 value) internal pure returns (uint176) {
        if (value > type(uint176).max) {
            revert SafeCastOverflowedUintDowncast(176, value);
        }
        return uint176(value);
    }

    /**
     * @dev Returns the downcasted uint168 from uint256, reverting on
     * overflow (when the input is greater than largest uint168).
     *
     * Counterpart to Solidity's `uint168` operator.
     *
     * Requirements:
     *
     * - input must fit into 168 bits
     */
    function toUint168(uint256 value) internal pure returns (uint168) {
        if (value > type(uint168).max) {
            revert SafeCastOverflowedUintDowncast(168, value);
        }
        return uint168(value);
    }

    /**
     * @dev Returns the downcasted uint160 from uint256, reverting on
     * overflow (when the input is greater than largest uint160).
     *
     * Counterpart to Solidity's `uint160` operator.
     *
     * Requirements:
     *
     * - input must fit into 160 bits
     */
    function toUint160(uint256 value) internal pure returns (uint160) {
        if (value > type(uint160).max) {
            revert SafeCastOverflowedUintDowncast(160, value);
        }
        return uint160(value);
    }

    /**
     * @dev Returns the downcasted uint152 from uint256, reverting on
     * overflow (when the input is greater than largest uint152).
     *
     * Counterpart to Solidity's `uint152` operator.
     *
     * Requirements:
     *
     * - input must fit into 152 bits
     */
    function toUint152(uint256 value) internal pure returns (uint152) {
        if (value > type(uint152).max) {
            revert SafeCastOverflowedUintDowncast(152, value);
        }
        return uint152(value);
    }

    /**
     * @dev Returns the downcasted uint144 from uint256, reverting on
     * overflow (when the input is greater than largest uint144).
     *
     * Counterpart to Solidity's `uint144` operator.
     *
     * Requirements:
     *
     * - input must fit into 144 bits
     */
    function toUint144(uint256 value) internal pure returns (uint144) {
        if (value > type(uint144).max) {
            revert SafeCastOverflowedUintDowncast(144, value);
        }
        return uint144(value);
    }

    /**
     * @dev Returns the downcasted uint136 from uint256, reverting on
     * overflow (when the input is greater than largest uint136).
     *
     * Counterpart to Solidity's `uint136` operator.
     *
     * Requirements:
     *
     * - input must fit into 136 bits
     */
    function toUint136(uint256 value) internal pure returns (uint136) {
        if (value > type(uint136).max) {
            revert SafeCastOverflowedUintDowncast(136, value);
        }
        return uint136(value);
    }

    /**
     * @dev Returns the downcasted uint128 from uint256, reverting on
     * overflow (when the input is greater than largest uint128).
     *
     * Counterpart to Solidity's `uint128` operator.
     *
     * Requirements:
     *
     * - input must fit into 128 bits
     */
    function toUint128(uint256 value) internal pure returns (uint128) {
        if (value > type(uint128).max) {
            revert SafeCastOverflowedUintDowncast(128, value);
        }
        return uint128(value);
    }

    /**
     * @dev Returns the downcasted uint120 from uint256, reverting on
     * overflow (when the input is greater than largest uint120).
     *
     * Counterpart to Solidity's `uint120` operator.
     *
     * Requirements:
     *
     * - input must fit into 120 bits
     */
    function toUint120(uint256 value) internal pure returns (uint120) {
        if (value > type(uint120).max) {
            revert SafeCastOverflowedUintDowncast(120, value);
        }
        return uint120(value);
    }

    /**
     * @dev Returns the downcasted uint112 from uint256, reverting on
     * overflow (when the input is greater than largest uint112).
     *
     * Counterpart to Solidity's `uint112` operator.
     *
     * Requirements:
     *
     * - input must fit into 112 bits
     */
    function toUint112(uint256 value) internal pure returns (uint112) {
        if (value > type(uint112).max) {
            revert SafeCastOverflowedUintDowncast(112, value);
        }
        return uint112(value);
    }

    /**
     * @dev Returns the downcasted uint104 from uint256, reverting on
     * overflow (when the input is greater than largest uint104).
     *
     * Counterpart to Solidity's `uint104` operator.
     *
     * Requirements:
     *
     * - input must fit into 104 bits
     */
    function toUint104(uint256 value) internal pure returns (uint104) {
        if (value > type(uint104).max) {
            revert SafeCastOverflowedUintDowncast(104, value);
        }
        return uint104(value);
    }

    /**
     * @dev Returns the downcasted uint96 from uint256, reverting on
     * overflow (when the input is greater than largest uint96).
     *
     * Counterpart to Solidity's `uint96` operator.
     *
     * Requirements:
     *
     * - input must fit into 96 bits
     */
    function toUint96(uint256 value) internal pure returns (uint96) {
        if (value > type(uint96).max) {
            revert SafeCastOverflowedUintDowncast(96, value);
        }
        return uint96(value);
    }

    /**
     * @dev Returns the downcasted uint88 from uint256, reverting on
     * overflow (when the input is greater than largest uint88).
     *
     * Counterpart to Solidity's `uint88` operator.
     *
     * Requirements:
     *
     * - input must fit into 88 bits
     */
    function toUint88(uint256 value) internal pure returns (uint88) {
        if (value > type(uint88).max) {
            revert SafeCastOverflowedUintDowncast(88, value);
        }
        return uint88(value);
    }

    /**
     * @dev Returns the downcasted uint80 from uint256, reverting on
     * overflow (when the input is greater than largest uint80).
     *
     * Counterpart to Solidity's `uint80` operator.
     *
     * Requirements:
     *
     * - input must fit into 80 bits
     */
    function toUint80(uint256 value) internal pure returns (uint80) {
        if (value > type(uint80).max) {
            revert SafeCastOverflowedUintDowncast(80, value);
        }
        return uint80(value);
    }

    /**
     * @dev Returns the downcasted uint72 from uint256, reverting on
     * overflow (when the input is greater than largest uint72).
     *
     * Counterpart to Solidity's `uint72` operator.
     *
     * Requirements:
     *
     * - input must fit into 72 bits
     */
    function toUint72(uint256 value) internal pure returns (uint72) {
        if (value > type(uint72).max) {
            revert SafeCastOverflowedUintDowncast(72, value);
        }
        return uint72(value);
    }

    /**
     * @dev Returns the downcasted uint64 from uint256, reverting on
     * overflow (when the input is greater than largest uint64).
     *
     * Counterpart to Solidity's `uint64` operator.
     *
     * Requirements:
     *
     * - input must fit into 64 bits
     */
    function toUint64(uint256 value) internal pure returns (uint64) {
        if (value > type(uint64).max) {
            revert SafeCastOverflowedUintDowncast(64, value);
        }
        return uint64(value);
    }

    /**
     * @dev Returns the downcasted uint56 from uint256, reverting on
     * overflow (when the input is greater than largest uint56).
     *
     * Counterpart to Solidity's `uint56` operator.
     *
     * Requirements:
     *
     * - input must fit into 56 bits
     */
    function toUint56(uint256 value) internal pure returns (uint56) {
        if (value > type(uint56).max) {
            revert SafeCastOverflowedUintDowncast(56, value);
        }
        return uint56(value);
    }

    /**
     * @dev Returns the downcasted uint48 from uint256, reverting on
     * overflow (when the input is greater than largest uint48).
     *
     * Counterpart to Solidity's `uint48` operator.
     *
     * Requirements:
     *
     * - input must fit into 48 bits
     */
    function toUint48(uint256 value) internal pure returns (uint48) {
        if (value > type(uint48).max) {
            revert SafeCastOverflowedUintDowncast(48, value);
        }
        return uint48(value);
    }

    /**
     * @dev Returns the downcasted uint40 from uint256, reverting on
     * overflow (when the input is greater than largest uint40).
     *
     * Counterpart to Solidity's `uint40` operator.
     *
     * Requirements:
     *
     * - input must fit into 40 bits
     */
    function toUint40(uint256 value) internal pure returns (uint40) {
        if (value > type(uint40).max) {
            revert SafeCastOverflowedUintDowncast(40, value);
        }
        return uint40(value);
    }

    /**
     * @dev Returns the downcasted uint32 from uint256, reverting on
     * overflow (when the input is greater than largest uint32).
     *
     * Counterpart to Solidity's `uint32` operator.
     *
     * Requirements:
     *
     * - input must fit into 32 bits
     */
    function toUint32(uint256 value) internal pure returns (uint32) {
        if (value > type(uint32).max) {
            revert SafeCastOverflowedUintDowncast(32, value);
        }
        return uint32(value);
    }

    /**
     * @dev Returns the downcasted uint24 from uint256, reverting on
     * overflow (when the input is greater than largest uint24).
     *
     * Counterpart to Solidity's `uint24` operator.
     *
     * Requirements:
     *
     * - input must fit into 24 bits
     */
    function toUint24(uint256 value) internal pure returns (uint24) {
        if (value > type(uint24).max) {
            revert SafeCastOverflowedUintDowncast(24, value);
        }
        return uint24(value);
    }

    /**
     * @dev Returns the downcasted uint16 from uint256, reverting on
     * overflow (when the input is greater than largest uint16).
     *
     * Counterpart to Solidity's `uint16` operator.
     *
     * Requirements:
     *
     * - input must fit into 16 bits
     */
    function toUint16(uint256 value) internal pure returns (uint16) {
        if (value > type(uint16).max) {
            revert SafeCastOverflowedUintDowncast(16, value);
        }
        return uint16(value);
    }

    /**
     * @dev Returns the downcasted uint8 from uint256, reverting on
     * overflow (when the input is greater than largest uint8).
     *
     * Counterpart to Solidity's `uint8` operator.
     *
     * Requirements:
     *
     * - input must fit into 8 bits
     */
    function toUint8(uint256 value) internal pure returns (uint8) {
        if (value > type(uint8).max) {
            revert SafeCastOverflowedUintDowncast(8, value);
        }
        return uint8(value);
    }

    /**
     * @dev Converts a signed int256 into an unsigned uint256.
     *
     * Requirements:
     *
     * - input must be greater than or equal to 0.
     */
    function toUint256(int256 value) internal pure returns (uint256) {
        if (value < 0) {
            revert SafeCastOverflowedIntToUint(value);
        }
        return uint256(value);
    }

    /**
     * @dev Returns the downcasted int248 from int256, reverting on
     * overflow (when the input is less than smallest int248 or
     * greater than largest int248).
     *
     * Counterpart to Solidity's `int248` operator.
     *
     * Requirements:
     *
     * - input must fit into 248 bits
     */
    function toInt248(int256 value) internal pure returns (int248 downcasted) {
        downcasted = int248(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(248, value);
        }
    }

    /**
     * @dev Returns the downcasted int240 from int256, reverting on
     * overflow (when the input is less than smallest int240 or
     * greater than largest int240).
     *
     * Counterpart to Solidity's `int240` operator.
     *
     * Requirements:
     *
     * - input must fit into 240 bits
     */
    function toInt240(int256 value) internal pure returns (int240 downcasted) {
        downcasted = int240(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(240, value);
        }
    }

    /**
     * @dev Returns the downcasted int232 from int256, reverting on
     * overflow (when the input is less than smallest int232 or
     * greater than largest int232).
     *
     * Counterpart to Solidity's `int232` operator.
     *
     * Requirements:
     *
     * - input must fit into 232 bits
     */
    function toInt232(int256 value) internal pure returns (int232 downcasted) {
        downcasted = int232(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(232, value);
        }
    }

    /**
     * @dev Returns the downcasted int224 from int256, reverting on
     * overflow (when the input is less than smallest int224 or
     * greater than largest int224).
     *
     * Counterpart to Solidity's `int224` operator.
     *
     * Requirements:
     *
     * - input must fit into 224 bits
     */
    function toInt224(int256 value) internal pure returns (int224 downcasted) {
        downcasted = int224(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(224, value);
        }
    }

    /**
     * @dev Returns the downcasted int216 from int256, reverting on
     * overflow (when the input is less than smallest int216 or
     * greater than largest int216).
     *
     * Counterpart to Solidity's `int216` operator.
     *
     * Requirements:
     *
     * - input must fit into 216 bits
     */
    function toInt216(int256 value) internal pure returns (int216 downcasted) {
        downcasted = int216(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(216, value);
        }
    }

    /**
     * @dev Returns the downcasted int208 from int256, reverting on
     * overflow (when the input is less than smallest int208 or
     * greater than largest int208).
     *
     * Counterpart to Solidity's `int208` operator.
     *
     * Requirements:
     *
     * - input must fit into 208 bits
     */
    function toInt208(int256 value) internal pure returns (int208 downcasted) {
        downcasted = int208(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(208, value);
        }
    }

    /**
     * @dev Returns the downcasted int200 from int256, reverting on
     * overflow (when the input is less than smallest int200 or
     * greater than largest int200).
     *
     * Counterpart to Solidity's `int200` operator.
     *
     * Requirements:
     *
     * - input must fit into 200 bits
     */
    function toInt200(int256 value) internal pure returns (int200 downcasted) {
        downcasted = int200(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(200, value);
        }
    }

    /**
     * @dev Returns the downcasted int192 from int256, reverting on
     * overflow (when the input is less than smallest int192 or
     * greater than largest int192).
     *
     * Counterpart to Solidity's `int192` operator.
     *
     * Requirements:
     *
     * - input must fit into 192 bits
     */
    function toInt192(int256 value) internal pure returns (int192 downcasted) {
        downcasted = int192(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(192, value);
        }
    }

    /**
     * @dev Returns the downcasted int184 from int256, reverting on
     * overflow (when the input is less than smallest int184 or
     * greater than largest int184).
     *
     * Counterpart to Solidity's `int184` operator.
     *
     * Requirements:
     *
     * - input must fit into 184 bits
     */
    function toInt184(int256 value) internal pure returns (int184 downcasted) {
        downcasted = int184(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(184, value);
        }
    }

    /**
     * @dev Returns the downcasted int176 from int256, reverting on
     * overflow (when the input is less than smallest int176 or
     * greater than largest int176).
     *
     * Counterpart to Solidity's `int176` operator.
     *
     * Requirements:
     *
     * - input must fit into 176 bits
     */
    function toInt176(int256 value) internal pure returns (int176 downcasted) {
        downcasted = int176(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(176, value);
        }
    }

    /**
     * @dev Returns the downcasted int168 from int256, reverting on
     * overflow (when the input is less than smallest int168 or
     * greater than largest int168).
     *
     * Counterpart to Solidity's `int168` operator.
     *
     * Requirements:
     *
     * - input must fit into 168 bits
     */
    function toInt168(int256 value) internal pure returns (int168 downcasted) {
        downcasted = int168(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(168, value);
        }
    }

    /**
     * @dev Returns the downcasted int160 from int256, reverting on
     * overflow (when the input is less than smallest int160 or
     * greater than largest int160).
     *
     * Counterpart to Solidity's `int160` operator.
     *
     * Requirements:
     *
     * - input must fit into 160 bits
     */
    function toInt160(int256 value) internal pure returns (int160 downcasted) {
        downcasted = int160(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(160, value);
        }
    }

    /**
     * @dev Returns the downcasted int152 from int256, reverting on
     * overflow (when the input is less than smallest int152 or
     * greater than largest int152).
     *
     * Counterpart to Solidity's `int152` operator.
     *
     * Requirements:
     *
     * - input must fit into 152 bits
     */
    function toInt152(int256 value) internal pure returns (int152 downcasted) {
        downcasted = int152(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(152, value);
        }
    }

    /**
     * @dev Returns the downcasted int144 from int256, reverting on
     * overflow (when the input is less than smallest int144 or
     * greater than largest int144).
     *
     * Counterpart to Solidity's `int144` operator.
     *
     * Requirements:
     *
     * - input must fit into 144 bits
     */
    function toInt144(int256 value) internal pure returns (int144 downcasted) {
        downcasted = int144(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(144, value);
        }
    }

    /**
     * @dev Returns the downcasted int136 from int256, reverting on
     * overflow (when the input is less than smallest int136 or
     * greater than largest int136).
     *
     * Counterpart to Solidity's `int136` operator.
     *
     * Requirements:
     *
     * - input must fit into 136 bits
     */
    function toInt136(int256 value) internal pure returns (int136 downcasted) {
        downcasted = int136(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(136, value);
        }
    }

    /**
     * @dev Returns the downcasted int128 from int256, reverting on
     * overflow (when the input is less than smallest int128 or
     * greater than largest int128).
     *
     * Counterpart to Solidity's `int128` operator.
     *
     * Requirements:
     *
     * - input must fit into 128 bits
     */
    function toInt128(int256 value) internal pure returns (int128 downcasted) {
        downcasted = int128(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(128, value);
        }
    }

    /**
     * @dev Returns the downcasted int120 from int256, reverting on
     * overflow (when the input is less than smallest int120 or
     * greater than largest int120).
     *
     * Counterpart to Solidity's `int120` operator.
     *
     * Requirements:
     *
     * - input must fit into 120 bits
     */
    function toInt120(int256 value) internal pure returns (int120 downcasted) {
        downcasted = int120(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(120, value);
        }
    }

    /**
     * @dev Returns the downcasted int112 from int256, reverting on
     * overflow (when the input is less than smallest int112 or
     * greater than largest int112).
     *
     * Counterpart to Solidity's `int112` operator.
     *
     * Requirements:
     *
     * - input must fit into 112 bits
     */
    function toInt112(int256 value) internal pure returns (int112 downcasted) {
        downcasted = int112(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(112, value);
        }
    }

    /**
     * @dev Returns the downcasted int104 from int256, reverting on
     * overflow (when the input is less than smallest int104 or
     * greater than largest int104).
     *
     * Counterpart to Solidity's `int104` operator.
     *
     * Requirements:
     *
     * - input must fit into 104 bits
     */
    function toInt104(int256 value) internal pure returns (int104 downcasted) {
        downcasted = int104(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(104, value);
        }
    }

    /**
     * @dev Returns the downcasted int96 from int256, reverting on
     * overflow (when the input is less than smallest int96 or
     * greater than largest int96).
     *
     * Counterpart to Solidity's `int96` operator.
     *
     * Requirements:
     *
     * - input must fit into 96 bits
     */
    function toInt96(int256 value) internal pure returns (int96 downcasted) {
        downcasted = int96(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(96, value);
        }
    }

    /**
     * @dev Returns the downcasted int88 from int256, reverting on
     * overflow (when the input is less than smallest int88 or
     * greater than largest int88).
     *
     * Counterpart to Solidity's `int88` operator.
     *
     * Requirements:
     *
     * - input must fit into 88 bits
     */
    function toInt88(int256 value) internal pure returns (int88 downcasted) {
        downcasted = int88(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(88, value);
        }
    }

    /**
     * @dev Returns the downcasted int80 from int256, reverting on
     * overflow (when the input is less than smallest int80 or
     * greater than largest int80).
     *
     * Counterpart to Solidity's `int80` operator.
     *
     * Requirements:
     *
     * - input must fit into 80 bits
     */
    function toInt80(int256 value) internal pure returns (int80 downcasted) {
        downcasted = int80(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(80, value);
        }
    }

    /**
     * @dev Returns the downcasted int72 from int256, reverting on
     * overflow (when the input is less than smallest int72 or
     * greater than largest int72).
     *
     * Counterpart to Solidity's `int72` operator.
     *
     * Requirements:
     *
     * - input must fit into 72 bits
     */
    function toInt72(int256 value) internal pure returns (int72 downcasted) {
        downcasted = int72(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(72, value);
        }
    }

    /**
     * @dev Returns the downcasted int64 from int256, reverting on
     * overflow (when the input is less than smallest int64 or
     * greater than largest int64).
     *
     * Counterpart to Solidity's `int64` operator.
     *
     * Requirements:
     *
     * - input must fit into 64 bits
     */
    function toInt64(int256 value) internal pure returns (int64 downcasted) {
        downcasted = int64(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(64, value);
        }
    }

    /**
     * @dev Returns the downcasted int56 from int256, reverting on
     * overflow (when the input is less than smallest int56 or
     * greater than largest int56).
     *
     * Counterpart to Solidity's `int56` operator.
     *
     * Requirements:
     *
     * - input must fit into 56 bits
     */
    function toInt56(int256 value) internal pure returns (int56 downcasted) {
        downcasted = int56(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(56, value);
        }
    }

    /**
     * @dev Returns the downcasted int48 from int256, reverting on
     * overflow (when the input is less than smallest int48 or
     * greater than largest int48).
     *
     * Counterpart to Solidity's `int48` operator.
     *
     * Requirements:
     *
     * - input must fit into 48 bits
     */
    function toInt48(int256 value) internal pure returns (int48 downcasted) {
        downcasted = int48(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(48, value);
        }
    }

    /**
     * @dev Returns the downcasted int40 from int256, reverting on
     * overflow (when the input is less than smallest int40 or
     * greater than largest int40).
     *
     * Counterpart to Solidity's `int40` operator.
     *
     * Requirements:
     *
     * - input must fit into 40 bits
     */
    function toInt40(int256 value) internal pure returns (int40 downcasted) {
        downcasted = int40(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(40, value);
        }
    }

    /**
     * @dev Returns the downcasted int32 from int256, reverting on
     * overflow (when the input is less than smallest int32 or
     * greater than largest int32).
     *
     * Counterpart to Solidity's `int32` operator.
     *
     * Requirements:
     *
     * - input must fit into 32 bits
     */
    function toInt32(int256 value) internal pure returns (int32 downcasted) {
        downcasted = int32(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(32, value);
        }
    }

    /**
     * @dev Returns the downcasted int24 from int256, reverting on
     * overflow (when the input is less than smallest int24 or
     * greater than largest int24).
     *
     * Counterpart to Solidity's `int24` operator.
     *
     * Requirements:
     *
     * - input must fit into 24 bits
     */
    function toInt24(int256 value) internal pure returns (int24 downcasted) {
        downcasted = int24(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(24, value);
        }
    }

    /**
     * @dev Returns the downcasted int16 from int256, reverting on
     * overflow (when the input is less than smallest int16 or
     * greater than largest int16).
     *
     * Counterpart to Solidity's `int16` operator.
     *
     * Requirements:
     *
     * - input must fit into 16 bits
     */
    function toInt16(int256 value) internal pure returns (int16 downcasted) {
        downcasted = int16(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(16, value);
        }
    }

    /**
     * @dev Returns the downcasted int8 from int256, reverting on
     * overflow (when the input is less than smallest int8 or
     * greater than largest int8).
     *
     * Counterpart to Solidity's `int8` operator.
     *
     * Requirements:
     *
     * - input must fit into 8 bits
     */
    function toInt8(int256 value) internal pure returns (int8 downcasted) {
        downcasted = int8(value);
        if (downcasted != value) {
            revert SafeCastOverflowedIntDowncast(8, value);
        }
    }

    /**
     * @dev Converts an unsigned uint256 into a signed int256.
     *
     * Requirements:
     *
     * - input must be less than or equal to maxInt256.
     */
    function toInt256(uint256 value) internal pure returns (int256) {
        // Note: Unsafe cast below is okay because `type(int256).max` is guaranteed to be positive
        if (value > uint256(type(int256).max)) {
            revert SafeCastOverflowedUintToInt(value);
        }
        return int256(value);
    }

    /**
     * @dev Cast a boolean (false or true) to a uint256 (0 or 1) with no jump.
     */
    function toUint(bool b) internal pure returns (uint256 u) {
        assembly ("memory-safe") {
            u := iszero(iszero(b))
        }
    }
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/utils/math/SignedMath.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.1.0) (utils/math/SignedMath.sol)

pragma solidity ^0.8.20;

import {SafeCast} from "./SafeCast.sol";

/**
 * @dev Standard signed math utilities missing in the Solidity language.
 */
library SignedMath {
    /**
     * @dev Branchless ternary evaluation for `a ? b : c`. Gas costs are constant.
     *
     * IMPORTANT: This function may reduce bytecode size and consume less gas when used standalone.
     * However, the compiler may optimize Solidity ternary operations (i.e. `a ? b : c`) to only compute
     * one branch when needed, making this function more expensive.
     */
    function ternary(bool condition, int256 a, int256 b) internal pure returns (int256) {
        unchecked {
            // branchless ternary works because:
            // b ^ (a ^ b) == a
            // b ^ 0 == b
            return b ^ ((a ^ b) * int256(SafeCast.toUint(condition)));
        }
    }

    /**
     * @dev Returns the largest of two signed numbers.
     */
    function max(int256 a, int256 b) internal pure returns (int256) {
        return ternary(a > b, a, b);
    }

    /**
     * @dev Returns the smallest of two signed numbers.
     */
    function min(int256 a, int256 b) internal pure returns (int256) {
        return ternary(a < b, a, b);
    }

    /**
     * @dev Returns the average of two signed numbers without overflow.
     * The result is rounded towards zero.
     */
    function average(int256 a, int256 b) internal pure returns (int256) {
        // Formula from the book "Hacker's Delight"
        int256 x = (a & b) + ((a ^ b) >> 1);
        return x + (int256(uint256(x) >> 255) & (a ^ b));
    }

    /**
     * @dev Returns the absolute unsigned value of a signed value.
     */
    function abs(int256 n) internal pure returns (uint256) {
        unchecked {
            // Formula from the "Bit Twiddling Hacks" by Sean Eron Anderson.
            // Since `n` is a signed integer, the generated bytecode will use the SAR opcode to perform the right shift,
            // taking advantage of the most significant (or "sign" bit) in two's complement representation.
            // This opcode adds new most significant bits set to the value of the previous most significant bit. As a result,
            // the mask will either be `bytes32(0)` (if n is positive) or `~bytes32(0)` (if n is negative).
            int256 mask = n >> 255;

            // A `bytes32(0)` mask leaves the input unchanged, while a `~bytes32(0)` mask complements it.
            return uint256((n + mask) ^ mask);
        }
    }
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/utils/Bytes.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.6.0) (utils/Bytes.sol)

pragma solidity ^0.8.24;

import {Math} from "./math/Math.sol";

/**
 * @dev Bytes operations.
 */
library Bytes {
    /**
     * @dev Forward search for `s` in `buffer`
     * * If `s` is present in the buffer, returns the index of the first instance
     * * If `s` is not present in the buffer, returns type(uint256).max
     *
     * NOTE: replicates the behavior of https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Array/indexOf[Javascript's `Array.indexOf`]
     */
    function indexOf(bytes memory buffer, bytes1 s) internal pure returns (uint256) {
        return indexOf(buffer, s, 0);
    }

    /**
     * @dev Forward search for `s` in `buffer` starting at position `pos`
     * * If `s` is present in the buffer (at or after `pos`), returns the index of the next instance
     * * If `s` is not present in the buffer (at or after `pos`), returns type(uint256).max
     *
     * NOTE: replicates the behavior of https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Array/indexOf[Javascript's `Array.indexOf`]
     */
    function indexOf(bytes memory buffer, bytes1 s, uint256 pos) internal pure returns (uint256) {
        uint256 length = buffer.length;
        for (uint256 i = pos; i < length; ++i) {
            if (bytes1(_unsafeReadBytesOffset(buffer, i)) == s) {
                return i;
            }
        }
        return type(uint256).max;
    }

    /**
     * @dev Backward search for `s` in `buffer`
     * * If `s` is present in the buffer, returns the index of the last instance
     * * If `s` is not present in the buffer, returns type(uint256).max
     *
     * NOTE: replicates the behavior of https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Array/lastIndexOf[Javascript's `Array.lastIndexOf`]
     */
    function lastIndexOf(bytes memory buffer, bytes1 s) internal pure returns (uint256) {
        return lastIndexOf(buffer, s, type(uint256).max);
    }

    /**
     * @dev Backward search for `s` in `buffer` starting at position `pos`
     * * If `s` is present in the buffer (at or before `pos`), returns the index of the previous instance
     * * If `s` is not present in the buffer (at or before `pos`), returns type(uint256).max
     *
     * NOTE: replicates the behavior of https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Array/lastIndexOf[Javascript's `Array.lastIndexOf`]
     */
    function lastIndexOf(bytes memory buffer, bytes1 s, uint256 pos) internal pure returns (uint256) {
        unchecked {
            uint256 length = buffer.length;
            for (uint256 i = Math.min(Math.saturatingAdd(pos, 1), length); i > 0; --i) {
                if (bytes1(_unsafeReadBytesOffset(buffer, i - 1)) == s) {
                    return i - 1;
                }
            }
            return type(uint256).max;
        }
    }

    /**
     * @dev Copies the content of `buffer`, from `start` (included) to the end of `buffer` into a new bytes object in
     * memory.
     *
     * NOTE: replicates the behavior of https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Array/slice[Javascript's `Array.slice`]
     */
    function slice(bytes memory buffer, uint256 start) internal pure returns (bytes memory) {
        return slice(buffer, start, buffer.length);
    }

    /**
     * @dev Copies the content of `buffer`, from `start` (included) to `end` (excluded) into a new bytes object in
     * memory. The `end` argument is truncated to the length of the `buffer`.
     *
     * NOTE: replicates the behavior of https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Array/slice[Javascript's `Array.slice`]
     */
    function slice(bytes memory buffer, uint256 start, uint256 end) internal pure returns (bytes memory) {
        // sanitize
        end = Math.min(end, buffer.length);
        start = Math.min(start, end);

        // allocate and copy
        bytes memory result = new bytes(end - start);
        assembly ("memory-safe") {
            mcopy(add(result, 0x20), add(add(buffer, 0x20), start), sub(end, start))
        }

        return result;
    }

    /**
     * @dev Moves the content of `buffer`, from `start` (included) to the end of `buffer` to the start of that buffer,
     * and shrinks the buffer length accordingly, effectively overriding the content of buffer with buffer[start:].
     *
     * NOTE: This function modifies the provided buffer in place. If you need to preserve the original buffer, use {slice} instead
     */
    function splice(bytes memory buffer, uint256 start) internal pure returns (bytes memory) {
        return splice(buffer, start, buffer.length);
    }

    /**
     * @dev Moves the content of `buffer`, from `start` (included) to `end` (excluded) to the start of that buffer,
     * and shrinks the buffer length accordingly, effectively overriding the content of buffer with buffer[start:end].
     * The `end` argument is truncated to the length of the `buffer`.
     *
     * NOTE: This function modifies the provided buffer in place. If you need to preserve the original buffer, use {slice} instead
     */
    function splice(bytes memory buffer, uint256 start, uint256 end) internal pure returns (bytes memory) {
        // sanitize
        end = Math.min(end, buffer.length);
        start = Math.min(start, end);

        // move and resize
        assembly ("memory-safe") {
            mcopy(add(buffer, 0x20), add(add(buffer, 0x20), start), sub(end, start))
            mstore(buffer, sub(end, start))
        }

        return buffer;
    }

    /**
     * @dev Replaces bytes in `buffer` starting at `pos` with all bytes from `replacement`.
     *
     * Parameters are clamped to valid ranges (i.e. `pos` is clamped to `[0, buffer.length]`).
     * If `pos >= buffer.length`, no replacement occurs and the buffer is returned unchanged.
     *
     * NOTE: This function modifies the provided buffer in place.
     */
    function replace(bytes memory buffer, uint256 pos, bytes memory replacement) internal pure returns (bytes memory) {
        return replace(buffer, pos, replacement, 0, replacement.length);
    }

    /**
     * @dev Replaces bytes in `buffer` starting at `pos` with bytes from `replacement` starting at `offset`.
     * Copies at most `length` bytes from `replacement` to `buffer`.
     *
     * Parameters are clamped to valid ranges (i.e. `pos` is clamped to `[0, buffer.length]`, `offset` is
     * clamped to `[0, replacement.length]`, and `length` is clamped to `min(length, replacement.length - offset,
     * buffer.length - pos))`. If `pos >= buffer.length` or `offset >= replacement.length`, no replacement occurs
     * and the buffer is returned unchanged.
     *
     * NOTE: This function modifies the provided buffer in place.
     */
    function replace(
        bytes memory buffer,
        uint256 pos,
        bytes memory replacement,
        uint256 offset,
        uint256 length
    ) internal pure returns (bytes memory) {
        // sanitize
        pos = Math.min(pos, buffer.length);
        offset = Math.min(offset, replacement.length);
        length = Math.min(length, Math.min(replacement.length - offset, buffer.length - pos));

        // replace
        assembly ("memory-safe") {
            mcopy(add(add(buffer, 0x20), pos), add(add(replacement, 0x20), offset), length)
        }

        return buffer;
    }

    /**
     * @dev Concatenate an array of bytes into a single bytes object.
     *
     * For fixed bytes types, we recommend using the solidity built-in `bytes.concat` or (equivalent)
     * `abi.encodePacked`.
     *
     * NOTE: this could be done in assembly with a single loop that expands starting at the FMP, but that would be
     * significantly less readable. It might be worth benchmarking the savings of the full-assembly approach.
     */
    function concat(bytes[] memory buffers) internal pure returns (bytes memory) {
        uint256 length = 0;
        for (uint256 i = 0; i < buffers.length; ++i) {
            length += buffers[i].length;
        }

        bytes memory result = new bytes(length);

        uint256 offset = 0x20;
        for (uint256 i = 0; i < buffers.length; ++i) {
            bytes memory input = buffers[i];
            assembly ("memory-safe") {
                mcopy(add(result, offset), add(input, 0x20), mload(input))
            }
            unchecked {
                offset += input.length;
            }
        }

        return result;
    }

    /**
     * @dev Split each byte in `input` into two nibbles (4 bits each)
     *
     * Example: hex"01234567" → hex"0001020304050607"
     */
    function toNibbles(bytes memory input) internal pure returns (bytes memory output) {
        assembly ("memory-safe") {
            let length := mload(input)
            output := mload(0x40)
            mstore(0x40, add(add(output, 0x20), mul(length, 2)))
            mstore(output, mul(length, 2))
            for {
                let i := 0
            } lt(i, length) {
                i := add(i, 0x10)
            } {
                let chunk := shr(128, mload(add(add(input, 0x20), i)))
                chunk := and(
                    0x0000000000000000ffffffffffffffff0000000000000000ffffffffffffffff,
                    or(shl(64, chunk), chunk)
                )
                chunk := and(
                    0x00000000ffffffff00000000ffffffff00000000ffffffff00000000ffffffff,
                    or(shl(32, chunk), chunk)
                )
                chunk := and(
                    0x0000ffff0000ffff0000ffff0000ffff0000ffff0000ffff0000ffff0000ffff,
                    or(shl(16, chunk), chunk)
                )
                chunk := and(
                    0x00ff00ff00ff00ff00ff00ff00ff00ff00ff00ff00ff00ff00ff00ff00ff00ff,
                    or(shl(8, chunk), chunk)
                )
                chunk := and(
                    0x0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f0f,
                    or(shl(4, chunk), chunk)
                )
                mstore(add(add(output, 0x20), mul(i, 2)), chunk)
            }
        }
    }

    /**
     * @dev Returns true if the two byte buffers are equal.
     */
    function equal(bytes memory a, bytes memory b) internal pure returns (bool) {
        return a.length == b.length && keccak256(a) == keccak256(b);
    }

    /**
     * @dev Reverses the byte order of a bytes32 value, converting between little-endian and big-endian.
     * Inspired by https://graphics.stanford.edu/~seander/bithacks.html#ReverseParallel[Reverse Parallel]
     */
    function reverseBytes32(bytes32 value) internal pure returns (bytes32) {
        value = // swap bytes
            ((value >> 8) & 0x00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF) |
            ((value & 0x00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF00FF) << 8);
        value = // swap 2-byte long pairs
            ((value >> 16) & 0x0000FFFF0000FFFF0000FFFF0000FFFF0000FFFF0000FFFF0000FFFF0000FFFF) |
            ((value & 0x0000FFFF0000FFFF0000FFFF0000FFFF0000FFFF0000FFFF0000FFFF0000FFFF) << 16);
        value = // swap 4-byte long pairs
            ((value >> 32) & 0x00000000FFFFFFFF00000000FFFFFFFF00000000FFFFFFFF00000000FFFFFFFF) |
            ((value & 0x00000000FFFFFFFF00000000FFFFFFFF00000000FFFFFFFF00000000FFFFFFFF) << 32);
        value = // swap 8-byte long pairs
            ((value >> 64) & 0x0000000000000000FFFFFFFFFFFFFFFF0000000000000000FFFFFFFFFFFFFFFF) |
            ((value & 0x0000000000000000FFFFFFFFFFFFFFFF0000000000000000FFFFFFFFFFFFFFFF) << 64);
        return (value >> 128) | (value << 128); // swap 16-byte long pairs
    }

    /// @dev Same as {reverseBytes32} but optimized for 128-bit values.
    function reverseBytes16(bytes16 value) internal pure returns (bytes16) {
        value = // swap bytes
            ((value & 0xFF00FF00FF00FF00FF00FF00FF00FF00) >> 8) | ((value & 0x00FF00FF00FF00FF00FF00FF00FF00FF) << 8);
        value = // swap 2-byte long pairs
            ((value & 0xFFFF0000FFFF0000FFFF0000FFFF0000) >> 16) | ((value & 0x0000FFFF0000FFFF0000FFFF0000FFFF) << 16);
        value = // swap 4-byte long pairs
            ((value & 0xFFFFFFFF00000000FFFFFFFF00000000) >> 32) | ((value & 0x00000000FFFFFFFF00000000FFFFFFFF) << 32);
        return (value >> 64) | (value << 64); // swap 8-byte long pairs
    }

    /// @dev Same as {reverseBytes32} but optimized for 64-bit values.
    function reverseBytes8(bytes8 value) internal pure returns (bytes8) {
        value = ((value & 0xFF00FF00FF00FF00) >> 8) | ((value & 0x00FF00FF00FF00FF) << 8); // swap bytes
        value = ((value & 0xFFFF0000FFFF0000) >> 16) | ((value & 0x0000FFFF0000FFFF) << 16); // swap 2-byte long pairs
        return (value >> 32) | (value << 32); // swap 4-byte long pairs
    }

    /// @dev Same as {reverseBytes32} but optimized for 32-bit values.
    function reverseBytes4(bytes4 value) internal pure returns (bytes4) {
        value = ((value & 0xFF00FF00) >> 8) | ((value & 0x00FF00FF) << 8); // swap bytes
        return (value >> 16) | (value << 16); // swap 2-byte long pairs
    }

    /// @dev Same as {reverseBytes32} but optimized for 16-bit values.
    function reverseBytes2(bytes2 value) internal pure returns (bytes2) {
        return (value >> 8) | (value << 8);
    }

    /**
     * @dev Counts the number of leading zero bits a bytes array. Returns `8 * buffer.length`
     * if the buffer is all zeros.
     */
    function clz(bytes memory buffer) internal pure returns (uint256) {
        for (uint256 i = 0; i < buffer.length; i += 0x20) {
            bytes32 chunk = _unsafeReadBytesOffset(buffer, i);
            if (chunk != bytes32(0)) {
                return Math.min(8 * i + Math.clz(uint256(chunk)), 8 * buffer.length);
            }
        }
        return 8 * buffer.length;
    }

    /**
     * @dev Reads a bytes32 from a bytes array without bounds checking.
     *
     * NOTE: making this function internal would mean it could be used with memory unsafe offset, and marking the
     * assembly block as such would prevent some optimizations.
     */
    function _unsafeReadBytesOffset(bytes memory buffer, uint256 offset) private pure returns (bytes32 value) {
        // This is not memory safe in the general case, but all calls to this private function are within bounds.
        assembly ("memory-safe") {
            value := mload(add(add(buffer, 0x20), offset))
        }
    }
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/utils/introspection/IERC165.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.4.0) (utils/introspection/IERC165.sol)

pragma solidity >=0.4.16;

/**
 * @dev Interface of the ERC-165 standard, as defined in the
 * https://eips.ethereum.org/EIPS/eip-165[ERC].
 *
 * Implementers can declare support of contract interfaces, which can then be
 * queried by others ({ERC165Checker}).
 *
 * For an implementation, see {ERC165}.
 */
interface IERC165 {
    /**
     * @dev Returns true if this contract implements the interface defined by
     * `interfaceId`. See the corresponding
     * https://eips.ethereum.org/EIPS/eip-165#how-interfaces-are-identified[ERC section]
     * to learn more about how these ids are created.
     *
     * This function call must use less than 30 000 gas.
     */
    function supportsInterface(bytes4 interfaceId) external view returns (bool);
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/utils/Panic.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.1.0) (utils/Panic.sol)

pragma solidity ^0.8.20;

/**
 * @dev Helper library for emitting standardized panic codes.
 *
 * ```solidity
 * contract Example {
 *      using Panic for uint256;
 *
 *      // Use any of the declared internal constants
 *      function foo() { Panic.GENERIC.panic(); }
 *
 *      // Alternatively
 *      function foo() { Panic.panic(Panic.GENERIC); }
 * }
 * ```
 *
 * Follows the list from https://github.com/ethereum/solidity/blob/v0.8.24/libsolutil/ErrorCodes.h[libsolutil].
 *
 * _Available since v5.1._
 */
// slither-disable-next-line unused-state
library Panic {
    /// @dev generic / unspecified error
    uint256 internal constant GENERIC = 0x00;
    /// @dev used by the assert() builtin
    uint256 internal constant ASSERT = 0x01;
    /// @dev arithmetic underflow or overflow
    uint256 internal constant UNDER_OVERFLOW = 0x11;
    /// @dev division or modulo by zero
    uint256 internal constant DIVISION_BY_ZERO = 0x12;
    /// @dev enum conversion error
    uint256 internal constant ENUM_CONVERSION_ERROR = 0x21;
    /// @dev invalid encoding in storage
    uint256 internal constant STORAGE_ENCODING_ERROR = 0x22;
    /// @dev empty array pop
    uint256 internal constant EMPTY_ARRAY_POP = 0x31;
    /// @dev array out of bounds access
    uint256 internal constant ARRAY_OUT_OF_BOUNDS = 0x32;
    /// @dev resource error (too large allocation or too large array)
    uint256 internal constant RESOURCE_ERROR = 0x41;
    /// @dev calling invalid internal function
    uint256 internal constant INVALID_INTERNAL_FUNCTION = 0x51;

    /// @dev Reverts with a panic code. Recommended to use with
    /// the internal constants with predefined codes.
    function panic(uint256 code) internal pure {
        assembly ("memory-safe") {
            mstore(0x00, 0x4e487b71)
            mstore(0x20, code)
            revert(0x1c, 0x24)
        }
    }
}

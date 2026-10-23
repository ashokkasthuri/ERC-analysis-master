// SPDX-License-Identifier: UNLICENSED
// Flattened source downloaded from Etherscan
// Address: 0xc664f80dff9655766398e86a6b95af76660fa66d
// Contract Name: SwapWizardLiquidityRouter



// ============================================================
// FILE: src/SwapWizardLiquidityRouter.sol
// ============================================================
// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.28;

//
//
//                                                               ***#
//                                                            #=*@@@@#+*
//                                                          @-+%@@@@@@%#+=@                                             =
//                                                         +=%@@@%@@@@@@%#+-#                                          +*
//                                                       @-++=---*#*@@@@@@%#--                                       #::.--
//                                                      *-#      +-@@@@@@%@@%*:#                                    -*=::.:+
//                                                               =*+%@@@%*+***+::*                                -   *+::-*    :.-
//                                                              %-*+#@@@@@%#*+-::.+                      -:.:::-             - --=
//                                                              =:#%##%@@@@@@%%##*++++==-=*%            -.:..::-:-  -::----------- -
//                                                             *-=*#%@@@@@@@@@@#*+=---===++++=-*        =.-:..::-:=------------=---=-
//                                                          %-:=#%@@@@%#==+#%@@@@@@@@@@@@@@@#-+         #---:..:-:=----------=::-::-:-
//                                                      %=:=*+=-=*%@@@@@@@@@@@@@@+@@@@@@@+*%             **::::::+------------.::...:--
//                                                    =.-#%@@@@@@@@@*%@@@@@@@@@@@+@@##@@                   =++=*--------::---+:--:..:-:=
//                                                   #-=#%@@@@@@@@@@#@*%@@@@@@@@@-%                            =------::..::--+:---::-.+
//                                                   #+=----=+*%@@@@+@@@@@@@@@%%%=                            ==-----::....:---++--::=#
//                                              :-+=-=--=+*#%%%%*=#@+%@@@@@@@%%%*%                       #=:::= -----:......:-----==
//                                             + +-:--=+*####***@@@*+@@@@@@@#%%#-                         *::.:-=----:.....:-------     -
//                               *=+   *+===+*+=-:==+##%%%%%@@@@%#%@@#+@@@@@@%@%#-#                        #*-::=-----...::--:---==
//                            +=    *+-======:=-:=*###%-.-+###@@@@@@%@@*#@@@@%@@#-==                         +*= =----.:-----------
//                              #+++++=++==-.:=**####.:::-=#@@@@@@@@@@@@@*@@@@@%+**:*=*                       =   ---.---------:::=
//                                 +#****+=++=**+*%#-%**%@@@%#@@@%@@@@@@@@@#@@@#%*+%+=-*                        =  +:========:...=+
//                                 #+===++=****##  +*=%%%@@@@@@%%@@@%%@@@@@#++-#%@##*=*+@                         #-=      =::::*#
//                                     +***+#     %-+%%%@@@@@@@@@@@%@@@@@@@*%%**@%#+#@#*-%                       #**#      #++##%
//                                               %:+##%%@@@@@@@@@@@@@@@@@@@@%#%@@@@@%#%#*=@                     *++#
//                                              *.**=#%@@@@@@@@@@@@@@@@@@@@@@%%%%%@@@#%#%#=%       +           #+#%
//                                             #:+:*#%@@@@@@@@@@@@@@@@@%+..........:+%%%%%#+#+=....=          @*%%
//                                            +.:+#%%@@@%@@@@@@@@@@%+:::::::::......:%@+...........*      +=+==%++#
//                                          *::+++#%%#%@@@@@@@@@@#------:::::::::..:%@@@#:........:*+++=+=%%@%#*+@
//                                        #-.-+*###%@@@#@@@@@@@%-===-----::-=++=-:.#@@@@%:........*#=*=%#%%@*####
//                                      *:--:=+++*%@@@@@@@@@@@*-=====--=%@@@@@@@@@@@@@@=.........:%##+@@@@@*%%%%
//                                 ++*=:-=:-+***#%%%@@@@@@@@@+=+====-+@@@@@@@@@@@@@@@*::::::.+::.=%%#*@@@%*%%%@
//                              **+==:--=#::=**#%@%@@@%@@@@@#=++===:%@@@@@@@@@@@@@@#:::::::+%@%*:*@%%#@@@*@%%
//                +==++====-==---=+++:*#:-%@%++%@@@@@@%%@@@%-++++=-@@@@@@@@@@@@@@%:-----:=@@@@@@@@@%#%@@#%%%
//         ===+=       #%#*   **=+==*#+*@@@=%@@%#@@@%@#@@@@#+++++-#@@@@@@@@@@@@%=-------%@@@@@@@@@@@#@@#@%%@
//           #+**++=++* *+++++*=+**#%+%%*=+#%@@@%%@@%@#@@@@++++++=@@@@@@@@@@@@+-==----#@@@@@%*=..=@@#@@%%@
//                #**++++******#%%%%#-+#%@##%%@@@*@@#%%@@@@=++++++@@@@@@@@@@+-=====-#@@@@@@=:::::-@@%@@%%
//                    @%%#%%@%%####%*%@@@@*#%@@@@*@%#%@@@@@+++++++@@@@@@@@*-++===-*@@@@@@@@*:--::=@@%@@#@
//               ##*#%**#*#**%%%%@%-%%@@@%*#@@@@%%@##%@@@@@*+++++-@@@@@@#-+++++=+@@@@@@@@@@+-----+@@%@%@
//                               @%*#%%%@@%@@@@@#%**@@@@@@@%--*%@@@@@@%-++++++=@@@@@@@@@@@@:-----*@@@%%
//                             %*%%+##%%%@@@@@@##*#@@@@%%@@@@@@@@@@@@=***+++=%@@@@@@@@@@@@+=====:@@@%%
//                         %%#%%@ %@@@%%@@%#%%*+#@@@@@%%@@@@%@@@@@@=+****+=%@@@@@@@@@@@@@=======%@@%@
//                  **%***#%@  ###%@%@@@#+*##*%@@@@@#%%@@@@#+=%@@++*****=*@@@@@@@@@@@@@#-++++==*@@@
//                #%@       #**%%%%@@@=+#@@%**#@@@%*%#@@@@@+**+-=*****+*@@@@@@@@@@@@@*=++++++=*%%@
//                      **##%%  %%%#*@*=+*##*@@@@####@@@@@%-********++@@@@++#%%%*+=+******++-%@%@
//                           %%#-+*#=+#%@%%@@@@#*##@@@@@@@+********=%@@@@+****************=%@%%%
//                        #*+*#+-%%##*%@@@@@@*+##@@@@@@@@@=*********-@@@=**************+=@@@%@@
//                 *+===**++#%%%##**%@@@@@@*###%@@@%%@@@@*+*****+=*@@@@@*=*********+=#@@@@%*@@
//                           % @@@%%%@@@@*=##@@@@%@@@@@@@-++*@@@@@@@@@@@@@@@@@@@@@@@@@@@@#%@
//                       ##*%%##@  %% ###*%@%#@@@@@@@@#@@%@@@@@@@@@@@@@@@@@@@@%#**#@%**#%@@
//                                  %##%%% %#%@@@@@@*##%@@@@@@@@@@%%@@@@@@@+*#%%@@*#%%%@
//                               %*##@    %++++===*%%@@@*++***+%@@*++**##*===+@@@%##
//                                       @-#% @@@%*#@@%%%%@@@*=--==+*@@*##%%%%%%%@@
//                                      % @**++*%%*#%##*#%@@%###%%%%*+*#%%@ @@   @
//                                          @@%#**#%  @#*####%%@  @@@@@
//                                                               #%@
//                                                             @
//                                                             @
//

// ╔════════════════════════════════════════════════════════════════════════════╗
// ║                   SwapWizard.xyz - SwapWizardLiquidityRouter               ║
// ╠════════════════════════════════════════════════════════════════════════════╣
// ║  Owner  : DeFiRe Labs — https://defire.business                            ║
// ║  Author : Carlos Mayorga — https://github.com/cmayorga/                    ║
// ║  License: BUSL-1.1 (expires 2036-02-08)                                    ║
// ╚════════════════════════════════════════════════════════════════════════════╝

import {IERC20}          from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Permit}    from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Permit.sol";
import {SafeERC20}       from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AccessControl}   from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

import {ILiquidityImplementation} from "./interfaces/ILiquidityImplementation.sol";
import {SwapWizardCore}           from "./SwapWizardCore.sol";
import {IWETH}                    from "./interfaces/IWETH.sol";
import {LiquidityRouterStorage}   from "./libraries/LiquidityRouterStorage.sol";

/*
 * REVERT CODES (R{x}):
 * R1  - Zero address not allowed
 * R2  - Zero amount
 * R3  - Adapter index out of bounds
 * R4  - Adapter is disabled
 * R5  - Implementation is not a contract
 * R6  - Empty name not allowed
 * R7  - Invalid msg.value
 * R8  - Deadline expired
 * R9  - ETH transfer failed
 * R10 - Empty deposits array
 * R11 - Multiple native deposits in multi-token operation
 */

contract SwapWizardLiquidityRouter is AccessControl, ReentrancyGuard {
    using SafeERC20 for IERC20;

    // ── Sentinels / constants ────────────────────────────────────────────────
    address public constant NATIVE = address(0);

    // ── Roles ────────────────────────────────────────────────────────────────
    bytes32 public constant ADMIN_ROLE     = keccak256("ADMIN_ROLE");
    bytes32 public constant EMERGENCY_ROLE = keccak256("EMERGENCY_ROLE");

    // ── Immutable per-chain config ───────────────────────────────────────────
    SwapWizardCore public immutable CORE;
    IWETH          public immutable WETH;

    // ── Events ───────────────────────────────────────────────────────────────
    event AdapterAdded(uint256 indexed idx, address indexed impl, bytes32 kind, string name);
    event AdapterUpdated(uint256 indexed idx, address indexed oldImpl, address indexed newImpl);
    event AdapterEnabledChanged(uint256 indexed idx, bool enabled);
    event ApprovalRevoked(address indexed token, address indexed spender);
    event FundsRescued(address indexed token, address indexed to, uint256 amount);

    event LiquidityAdded(
        uint256 indexed adapterIdx,
        address indexed caller,
        address tokenIn,
        uint256 amountIn,
        uint256 positionId
    );

    event LiquidityAddedMulti(
        uint256 indexed adapterIdx,
        address indexed caller,
        uint256 depositCount,
        uint256 positionId
    );

    event LiquidityRemoved(
        uint256 indexed adapterIdx,
        address indexed caller,
        address tokenOut,
        uint256 amountOut
    );

    event LiquidityRemovedMulti(
        uint256 indexed adapterIdx,
        address indexed caller,
        uint256 refundTokenCount
    );

    // ── Swap-leg descriptor ──────────────────────────────────────────────────
    /// @notice Describes a single swap to execute via SwapWizardCore. Built
    ///         off-chain by the quote endpoint; the Router replays them
    ///         atomically. Tokens are always ERC-20 (WETH, not NATIVE).
    struct SwapLeg {
        address tokenIn;
        address tokenOut;
        uint256 amountIn;
        uint256 slippageBps;
        uint256 dexIdx;
        bytes   execData;
    }

    // ── Multi-token deposit descriptor ──────────────────────────────────────
    struct TokenDeposit {
        address token;   // NATIVE (address(0)) for native ETH
        uint256 amount;
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Constructor
    // ═════════════════════════════════════════════════════════════════════════

    /// @param core_      Deployed SwapWizardCore (swap entry point).
    /// @param weth_      Canonical wrapped-native ERC-20 for this chain.
    /// @param admin_     Holder of ADMIN_ROLE + DEFAULT_ADMIN_ROLE.
    /// @param emergency_ Holder of EMERGENCY_ROLE.
    constructor(address core_, address weth_, address admin_, address emergency_) {
        require(
            core_ != address(0) && weth_ != address(0)
                && admin_ != address(0) && emergency_ != address(0),
            "R1"
        );
        CORE = SwapWizardCore(payable(core_));
        WETH = IWETH(weth_);
        _grantRole(DEFAULT_ADMIN_ROLE, admin_);
        _grantRole(ADMIN_ROLE, admin_);
        _grantRole(EMERGENCY_ROLE, emergency_);
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Admin — adapter registry
    // ═════════════════════════════════════════════════════════════════════════

    /// @notice Append a liquidity adapter to the registry. Index is permanent.
    function addAdapter(address impl, bytes32 kind_, string calldata name_)
        external
        onlyRole(ADMIN_ROLE)
        returns (uint256 idx)
    {
        require(impl != address(0), "R1");
        require(impl.code.length != 0, "R5");
        require(bytes(name_).length != 0, "R6");
        LiquidityRouterStorage.Layout storage $ = LiquidityRouterStorage.layout();
        idx = $.adapters.length;
        $.adapters.push(LiquidityRouterStorage.LiquidityAdapterEntry({
            impl: impl, kind: kind_, name: name_, enabled: true
        }));
        emit AdapterAdded(idx, impl, kind_, name_);
    }

    /// @notice Replace the implementation of an existing adapter, keeping its index, kind, and name.
    function updateAdapter(uint256 idx, address newImpl) external onlyRole(ADMIN_ROLE) {
        require(newImpl != address(0), "R1");
        require(newImpl.code.length != 0, "R5");
        LiquidityRouterStorage.Layout storage $ = LiquidityRouterStorage.layout();
        require(idx < $.adapters.length, "R3");
        address oldImpl = $.adapters[idx].impl;
        $.adapters[idx].impl = newImpl;
        emit AdapterUpdated(idx, oldImpl, newImpl);
    }

    /// @notice Pause/unpause an adapter without shifting its index.
    function setAdapterEnabled(uint256 idx, bool enabled_) external onlyRole(EMERGENCY_ROLE) {
        LiquidityRouterStorage.Layout storage $ = LiquidityRouterStorage.layout();
        require(idx < $.adapters.length, "R3");
        $.adapters[idx].enabled = enabled_;
        emit AdapterEnabledChanged(idx, enabled_);
    }

    /// @notice Revoke a cached infinite approval. Use in emergency if a
    ///         downstream position manager is compromised.
    function revokeApproval(address token_, address spender_) external onlyRole(ADMIN_ROLE) {
        require(token_ != address(0) && spender_ != address(0), "R1");
        LiquidityRouterStorage.Layout storage $ = LiquidityRouterStorage.layout();
        $.approved[spender_][token_] = false;
        IERC20(token_).forceApprove(spender_, 0);
        emit ApprovalRevoked(token_, spender_);
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Emergency — fund recovery
    // ═════════════════════════════════════════════════════════════════════════

    /// @notice Retrieve tokens accidentally sent to this contract.
    function rescueFunds(IERC20 token, uint256 amount, address to) external onlyRole(EMERGENCY_ROLE) {
        require(address(token) != address(0), "R1");
        require(to != address(0), "R1");
        require(amount != 0, "R2");
        token.safeTransfer(to, amount);
        emit FundsRescued(address(token), to, amount);
    }

    /// @notice Retrieve native ETH accidentally sent to this contract.
    function rescueETH(uint256 amount, address to) external onlyRole(EMERGENCY_ROLE) {
        require(to != address(0), "R1");
        require(amount != 0, "R2");
        (bool ok, ) = to.call{value: amount}("");
        require(ok, "R9");
        emit FundsRescued(NATIVE, to, amount);
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Views
    // ═════════════════════════════════════════════════════════════════════════

    function adapterCount() external view returns (uint256) {
        return LiquidityRouterStorage.layout().adapters.length;
    }

    function getAdapter(uint256 idx)
        external
        view
        returns (address impl, bytes32 kind_, string memory name_, bool enabled_)
    {
        LiquidityRouterStorage.Layout storage $ = LiquidityRouterStorage.layout();
        require(idx < $.adapters.length, "R3");
        LiquidityRouterStorage.LiquidityAdapterEntry storage a = $.adapters[idx];
        return (a.impl, a.kind, a.name, a.enabled);
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Add Liquidity
    // ═════════════════════════════════════════════════════════════════════════

    /// @notice Atomically swap `tokenIn` into the required pair tokens and
    ///         add liquidity to the pool identified by `adapterIdx`.
    ///
    /// @dev    Swap legs with `amountIn == type(uint256).max` are treated as
    ///         cleanup legs: they run AFTER the liquidity add to convert any
    ///         leftover dust back to `tokenIn`, ensuring the user gets a
    ///         single-token refund with no stray dust.
    ///
    /// @param  tokenIn            User's input token (NATIVE for native ETH).
    /// @param  amountIn           Total input amount.
    /// @param  adapterIdx         Index into the liquidity adapter registry.
    /// @param  token0             First token of the target pool (sorted).
    /// @param  token1             Second token of the target pool (sorted).
    /// @param  swapLegs           Pre-computed swap legs (via SwapWizardCore).
    ///                            Legs with a fixed `amountIn` run before the
    ///                            liquidity add; legs with `amountIn ==
    ///                            type(uint256).max` run after (cleanup).
    /// @param  liquidityExecData  Adapter-specific params (fee tier, tick
    ///                            range, slippage guards, etc.).
    /// @param  deadline           Timestamp after which the call reverts.
    /// @param  affiliateCode      Affiliate address for fee split (address(0) for default).
    /// @return positionId         NFT tokenId or 0 for fungible LP.
    function addLiquidity(
        address tokenIn,
        uint256 amountIn,
        uint256 adapterIdx,
        address token0,
        address token1,
        SwapLeg[] calldata swapLegs,
        bytes calldata liquidityExecData,
        uint256 deadline,
        address affiliateCode
    ) external payable nonReentrant returns (uint256 positionId) {
        return _addLiquidity(tokenIn, amountIn, adapterIdx, token0, token1, swapLegs, liquidityExecData, deadline, affiliateCode);
    }

    function _addLiquidity(
        address tokenIn,
        uint256 amountIn,
        uint256 adapterIdx,
        address token0,
        address token1,
        SwapLeg[] calldata swapLegs,
        bytes calldata liquidityExecData,
        uint256 deadline,
        address affiliateCode
    ) internal returns (uint256 positionId) {
        require(block.timestamp <= deadline, "R8");
        require(amountIn != 0, "R2");

        bool nativeIn = tokenIn == NATIVE;
        address effIn = nativeIn ? address(WETH) : tokenIn;

        _pullInbound(effIn, amountIn, nativeIn);

        uint256 cleanupStart = swapLegs.length;
        for (uint256 i; i < swapLegs.length; ++i) {
            if (swapLegs[i].amountIn == type(uint256).max) {
                cleanupStart = i;
                break;
            }
            _executeSwapLeg(swapLegs[i], deadline, affiliateCode);
        }

        uint256 amount0Desired = IERC20(token0).balanceOf(address(this));
        uint256 amount1Desired = IERC20(token1).balanceOf(address(this));

        address impl = _activeAdapter(adapterIdx);
        uint256 amount0Used;
        uint256 amount1Used;
        (positionId, amount0Used, amount1Used) = _delegateAddLiquidity(
            impl, token0, token1, amount0Desired, amount1Desired,
            msg.sender, deadline, liquidityExecData
        );

        for (uint256 i = cleanupStart; i < swapLegs.length; ++i) {
            _executeSwapLeg(swapLegs[i], deadline, affiliateCode);
        }

        _refundBalance(effIn, nativeIn);

        emit LiquidityAdded(adapterIdx, msg.sender, tokenIn, amountIn, positionId);
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Add Liquidity — Multi-Token
    // ═════════════════════════════════════════════════════════════════════════

    /// @notice Add liquidity from multiple input tokens at once. Each deposit
    ///         is pulled from the caller, then swap legs convert them into the
    ///         pair tokens required by the pool. At most one deposit may use
    ///         NATIVE (address(0)).
    ///
    /// @param  deposits           Array of (token, amount) deposits.
    /// @param  adapterIdx         Index into the liquidity adapter registry.
    /// @param  token0             First token of the target pool (sorted).
    /// @param  token1             Second token of the target pool (sorted).
    /// @param  swapLegs           Pre-computed swap legs (via SwapWizardCore).
    /// @param  liquidityExecData  Adapter-specific params.
    /// @param  deadline           Timestamp after which the call reverts.
    /// @param  affiliateCode      Affiliate address for fee split (address(0) for default).
    /// @return positionId         NFT tokenId or 0 for fungible LP.
    function addLiquidityMulti(
        TokenDeposit[] calldata deposits,
        uint256 adapterIdx,
        address token0,
        address token1,
        SwapLeg[] calldata swapLegs,
        bytes calldata liquidityExecData,
        uint256 deadline,
        address affiliateCode
    ) external payable nonReentrant returns (uint256 positionId) {
        require(block.timestamp <= deadline, "R8");
        require(deposits.length != 0, "R10");

        uint256 nativeCount;
        uint256 nativeTotal;
        for (uint256 i; i < deposits.length; ++i) {
            require(deposits[i].amount != 0, "R2");
            bool isNative = deposits[i].token == NATIVE;
            if (isNative) {
                ++nativeCount;
                nativeTotal += deposits[i].amount;
                WETH.deposit{value: deposits[i].amount}();
            } else {
                IERC20(deposits[i].token).safeTransferFrom(
                    msg.sender, address(this), deposits[i].amount
                );
            }
        }
        require(nativeCount <= 1, "R11");
        require(msg.value == nativeTotal, "R7");

        uint256 cleanupStart = swapLegs.length;
        for (uint256 i; i < swapLegs.length; ++i) {
            if (swapLegs[i].amountIn == type(uint256).max) {
                cleanupStart = i;
                break;
            }
            _executeSwapLeg(swapLegs[i], deadline, affiliateCode);
        }

        uint256 amount0Desired = IERC20(token0).balanceOf(address(this));
        uint256 amount1Desired = IERC20(token1).balanceOf(address(this));

        address impl = _activeAdapter(adapterIdx);
        (positionId, , ) = _delegateAddLiquidity(
            impl, token0, token1, amount0Desired, amount1Desired,
            msg.sender, deadline, liquidityExecData
        );

        for (uint256 i = cleanupStart; i < swapLegs.length; ++i) {
            _executeSwapLeg(swapLegs[i], deadline, affiliateCode);
        }

        for (uint256 i; i < deposits.length; ++i) {
            bool isNative = deposits[i].token == NATIVE;
            address eff = isNative ? address(WETH) : deposits[i].token;
            _refundBalance(eff, isNative);
        }

        emit LiquidityAddedMulti(adapterIdx, msg.sender, deposits.length, positionId);
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Add Liquidity with Permit — approve + add in a single transaction
    // ═════════════════════════════════════════════════════════════════════════

    /// @notice Same as `addLiquidity` but calls EIP-2612 `permit` first,
    ///         allowing token approval and liquidity add in one transaction.
    function addLiquidityWithPermit(
        address tokenIn,
        uint256 amountIn,
        uint256 adapterIdx,
        address token0,
        address token1,
        SwapLeg[] calldata swapLegs,
        bytes calldata liquidityExecData,
        uint256 deadline,
        address affiliateCode,
        uint256 permitDeadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external payable nonReentrant returns (uint256 positionId) {
        _tryPermit(tokenIn, amountIn, permitDeadline, v, r, s);
        return _addLiquidity(tokenIn, amountIn, adapterIdx, token0, token1, swapLegs, liquidityExecData, deadline, affiliateCode);
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Remove Liquidity
    // ═════════════════════════════════════════════════════════════════════════

    /// @notice Remove liquidity from a position, swap underlying tokens to
    ///         `tokenOut`, and deliver to the caller.
    ///
    /// @dev    For NFT-based positions (V3, Slipstream, Algebra, V4), the
    ///         caller must have approved this contract as operator on the
    ///         position manager before calling.
    ///         Swap legs should use `amountIn == type(uint256).max` so the
    ///         full collected balance is swapped, leaving no dust.
    ///
    /// @param  adapterIdx         Index into the liquidity adapter registry.
    /// @param  tokenOut           Desired output token (NATIVE for native ETH).
    /// @param  swapLegs           Pre-computed swap legs to convert underlying
    ///                            tokens to tokenOut. Built off-chain.
    /// @param  liquidityExecData  Adapter-specific params (positionId,
    ///                            liquidity amount, slippage guards, etc.).
    /// @param  deadline           Timestamp after which the call reverts.
    /// @param  affiliateCode      Affiliate address for fee split (address(0) for default).
    /// @return amountOut          Total tokenOut delivered to the caller.
    function removeLiquidity(
        uint256 adapterIdx,
        address tokenOut,
        SwapLeg[] calldata swapLegs,
        bytes calldata liquidityExecData,
        uint256 deadline,
        address affiliateCode
    ) external nonReentrant returns (uint256 amountOut) {
        require(block.timestamp <= deadline, "R8");

        address impl = _activeAdapter(adapterIdx);

        _delegateRemoveLiquidity(impl, address(this), deadline, liquidityExecData);

        for (uint256 i; i < swapLegs.length; ++i) {
            _executeSwapLeg(swapLegs[i], deadline, affiliateCode);
        }

        bool nativeOut = tokenOut == NATIVE;
        address effOut = nativeOut ? address(WETH) : tokenOut;
        amountOut = IERC20(effOut).balanceOf(address(this));

        if (nativeOut) {
            WETH.withdraw(amountOut);
            (bool ok, ) = msg.sender.call{value: amountOut}("");
            require(ok, "R9");
        } else {
            IERC20(effOut).safeTransfer(msg.sender, amountOut);
        }

        emit LiquidityRemoved(adapterIdx, msg.sender, tokenOut, amountOut);
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Remove Liquidity — Multi-Token
    // ═════════════════════════════════════════════════════════════════════════

    /// @notice Remove liquidity and distribute the proceeds across multiple
    ///         output tokens. Every swap leg is wrapped in a try/catch so that
    ///         a failed swap never locks funds — the router simply returns
    ///         whatever tokens it holds at the end.
    ///
    /// @param  adapterIdx         Index into the liquidity adapter registry.
    /// @param  refundTokens       List of tokens to sweep back to the caller
    ///                            at the end. Must include at least the pool's
    ///                            underlying tokens and every desired output
    ///                            token. Use NATIVE (address(0)) to unwrap WETH.
    /// @param  swapLegs           Pre-computed swap legs (via SwapWizardCore).
    /// @param  liquidityExecData  Adapter-specific params.
    /// @param  deadline           Timestamp after which the call reverts.
    /// @param  affiliateCode      Affiliate address for fee split (address(0) for default).
    function removeLiquidityMulti(
        uint256 adapterIdx,
        address[] calldata refundTokens,
        SwapLeg[] calldata swapLegs,
        bytes calldata liquidityExecData,
        uint256 deadline,
        address affiliateCode
    ) external nonReentrant {
        require(block.timestamp <= deadline, "R8");

        address impl = _activeAdapter(adapterIdx);

        _delegateRemoveLiquidity(impl, address(this), deadline, liquidityExecData);

        for (uint256 i; i < swapLegs.length; ++i) {
            _executeSafeSwapLeg(swapLegs[i], deadline, affiliateCode);
        }

        for (uint256 i; i < refundTokens.length; ++i) {
            bool isNative = refundTokens[i] == NATIVE;
            address eff = isNative ? address(WETH) : refundTokens[i];
            _refundBalance(eff, isNative);
        }

        emit LiquidityRemovedMulti(adapterIdx, msg.sender, refundTokens.length);
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Internal — swap execution via SwapWizardCore (Option A)
    // ═════════════════════════════════════════════════════════════════════════

    /// @dev Execute a single swap leg via external call to SwapWizardCore.
    ///      Core handles all fee logic (affiliate split, stablecoin conversion).
    ///      NATIVE (address(0)) is normalised to WETH.
    ///      When `amountIn == type(uint256).max`, the full balance of
    ///      `tokenIn` held by this contract is swapped (dust-free mode).
    ///      Silently skips if the resolved amount is zero.
    function _executeSwapLeg(SwapLeg calldata leg, uint256 deadline, address affiliateCode) internal {
        address tokenIn  = leg.tokenIn  == NATIVE ? address(WETH) : leg.tokenIn;
        address tokenOut = leg.tokenOut == NATIVE ? address(WETH) : leg.tokenOut;

        uint256 amt = leg.amountIn;
        if (amt == type(uint256).max) {
            amt = IERC20(tokenIn).balanceOf(address(this));
            if (amt == 0) return;
            try this._directSwap(tokenIn, tokenOut, amt, leg.slippageBps, deadline, leg.dexIdx, leg.execData, affiliateCode)
            {} catch {
                IERC20(tokenIn).safeTransfer(msg.sender, amt);
            }
            return;
        }
        this._directSwap(tokenIn, tokenOut, amt, leg.slippageBps, deadline, leg.dexIdx, leg.execData, affiliateCode);
    }

    /// @dev Like _executeSwapLeg but NEVER reverts on swap failure. On
    ///      failure the input tokens stay in the router and are swept to
    ///      the caller at the end of removeLiquidityMulti.
    function _executeSafeSwapLeg(SwapLeg calldata leg, uint256 deadline, address affiliateCode) internal {
        address tokenIn  = leg.tokenIn  == NATIVE ? address(WETH) : leg.tokenIn;
        address tokenOut = leg.tokenOut == NATIVE ? address(WETH) : leg.tokenOut;

        uint256 amt = leg.amountIn;
        if (amt == type(uint256).max) {
            amt = IERC20(tokenIn).balanceOf(address(this));
            if (amt == 0) return;
        }
        try this._directSwap(tokenIn, tokenOut, amt, leg.slippageBps, deadline, leg.dexIdx, leg.execData, affiliateCode)
        {} catch {}
    }

    /// @dev External entry point so internal try/catch can wrap the
    ///      call (try/catch only works on external calls).
    ///      MUST only be called by this contract.
    function _directSwap(
        address tokenIn, address tokenOut, uint256 amt, uint256 slippageBps,
        uint256 deadline, uint256 dexIdx, bytes calldata execData,
        address affiliateCode
    ) external {
        require(msg.sender == address(this), "R1");
        _directSwapInternal(tokenIn, tokenOut, amt, slippageBps, deadline, dexIdx, execData, affiliateCode);
    }

    /// @dev Calls Core.swapExactIn externally. Core handles transferFrom,
    ///      swap execution, fee split, and sends net back to this contract.
    function _directSwapInternal(
        address tokenIn, address tokenOut, uint256 amt, uint256 slippageBps,
        uint256 deadline, uint256 dexIdx, bytes calldata execData,
        address affiliateCode
    ) internal {
        _ensureCoreApproval(tokenIn);
        CORE.swapExactIn(tokenIn, tokenOut, amt, slippageBps, deadline, dexIdx, execData, affiliateCode);
    }

    /// @dev Lazy-approve Core to pull `token` from this contract.
    function _ensureCoreApproval(address token) internal {
        LiquidityRouterStorage.Layout storage $ = LiquidityRouterStorage.layout();
        if (!$.approved[address(CORE)][token]) {
            IERC20(token).forceApprove(address(CORE), type(uint256).max);
            $.approved[address(CORE)][token] = true;
        }
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Internal — permit helper
    // ═════════════════════════════════════════════════════════════════════════

    /// @dev Attempt EIP-2612 permit; silently ignore if it fails (the token
    ///      may already be approved, or permit may have been front-run).
    function _tryPermit(address token, uint256 amount, uint256 permitDeadline, uint8 v, bytes32 r, bytes32 s) internal {
        try IERC20Permit(token).permit(msg.sender, address(this), amount, permitDeadline, v, r, s) {} catch {}
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Internal — token handling
    // ═════════════════════════════════════════════════════════════════════════

    function _pullInbound(address token, uint256 amount, bool wrapNative) internal {
        if (wrapNative) {
            require(msg.value == amount, "R7");
            WETH.deposit{value: amount}();
        } else {
            require(msg.value == 0, "R7");
            IERC20(token).safeTransferFrom(msg.sender, address(this), amount);
        }
    }

    /// @dev Send remaining balance of `token` to `msg.sender`. Unwraps to
    ///      native ETH if `asNative` is true.
    function _refundBalance(address token, bool asNative) internal {
        uint256 bal = IERC20(token).balanceOf(address(this));
        if (bal == 0) return;
        if (asNative) {
            WETH.withdraw(bal);
            (bool ok, ) = msg.sender.call{value: bal}("");
            if (!ok) {
                WETH.deposit{value: bal}();
                IERC20(address(WETH)).safeTransfer(msg.sender, bal);
            }
        } else {
            IERC20(token).safeTransfer(msg.sender, bal);
        }
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Internal — adapter lookup
    // ═════════════════════════════════════════════════════════════════════════

    function _activeAdapter(uint256 idx) internal view returns (address) {
        LiquidityRouterStorage.Layout storage $ = LiquidityRouterStorage.layout();
        require(idx < $.adapters.length, "R3");
        LiquidityRouterStorage.LiquidityAdapterEntry storage a = $.adapters[idx];
        require(a.enabled, "R4");
        return a.impl;
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Internal — delegatecall dispatchers
    // ═════════════════════════════════════════════════════════════════════════

    function _delegateAddLiquidity(
        address impl,
        address token0,
        address token1,
        uint256 amount0Desired,
        uint256 amount1Desired,
        address recipient,
        uint256 deadline,
        bytes calldata execData
    ) internal returns (uint256 positionId, uint256 amount0Used, uint256 amount1Used) {
        (bool ok, bytes memory ret) = impl.delegatecall(
            abi.encodeCall(
                ILiquidityImplementation.addLiquidity,
                (token0, token1, amount0Desired, amount1Desired, recipient, deadline, execData)
            )
        );
        _bubbleOnFail(ok, ret);
        (positionId, amount0Used, amount1Used) = abi.decode(ret, (uint256, uint256, uint256));
    }

    function _delegateRemoveLiquidity(
        address impl,
        address recipient,
        uint256 deadline,
        bytes calldata execData
    ) internal returns (address token0, address token1, uint256 amount0, uint256 amount1) {
        (bool ok, bytes memory ret) = impl.delegatecall(
            abi.encodeCall(
                ILiquidityImplementation.removeLiquidity,
                (recipient, deadline, execData)
            )
        );
        _bubbleOnFail(ok, ret);
        (token0, token1, amount0, amount1) = abi.decode(ret, (address, address, uint256, uint256));
    }

    /// @dev Forwards the raw revert reason from a failed delegatecall.
    function _bubbleOnFail(bool ok, bytes memory ret) private pure {
        if (ok) return;
        if (ret.length == 0) revert("R3");
        assembly {
            revert(add(ret, 32), mload(ret))
        }
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Receive — accept native ETH/BNB (from WETH unwrap, PCS Vault, etc.)
    // ═════════════════════════════════════════════════════════════════════════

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
// FILE: lib/openzeppelin-contracts/contracts/token/ERC20/extensions/IERC20Permit.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.5.0) (token/ERC20/extensions/IERC20Permit.sol)

pragma solidity >=0.4.16;

/**
 * @dev Interface of the ERC-20 Permit extension allowing approvals to be made via signatures, as defined in
 * https://eips.ethereum.org/EIPS/eip-2612[ERC-2612].
 *
 * Adds the {permit} method, which can be used to change an account's ERC-20 allowance (see {IERC20-allowance}) by
 * presenting a message signed by the account. By not relying on {IERC20-approve}, the token holder account doesn't
 * need to send a transaction, and thus is not required to hold Ether at all.
 *
 * ==== Security Considerations
 *
 * There are two important considerations concerning the use of `permit`. The first is that a valid permit signature
 * expresses an allowance, and it should not be assumed to convey additional meaning. In particular, it should not be
 * considered as an intention to spend the allowance in any specific way. The second is that because permits have
 * built-in replay protection and can be submitted by anyone, they can be frontrun. A protocol that uses permits should
 * take this into consideration and allow a `permit` call to fail. Combining these two aspects, a pattern that may be
 * generally recommended is:
 *
 * ```solidity
 * function doThingWithPermit(..., uint256 value, uint256 deadline, uint8 v, bytes32 r, bytes32 s) public {
 *     try token.permit(msg.sender, address(this), value, deadline, v, r, s) {} catch {}
 *     doThing(..., value);
 * }
 *
 * function doThing(..., uint256 value) public {
 *     token.safeTransferFrom(msg.sender, address(this), value);
 *     ...
 * }
 * ```
 *
 * Observe that: 1) `msg.sender` is used as the owner, leaving no ambiguity as to the signer intent, and 2) the use of
 * `try/catch` allows the permit to fail and makes the code tolerant to frontrunning. (See also
 * {SafeERC20-safeTransferFrom}).
 *
 * Additionally, note that smart contract wallets (such as Argent or Safe) are not able to produce permit signatures, so
 * contracts should have entry points that don't rely on permit.
 */
interface IERC20Permit {
    /**
     * @dev Sets `value` as the allowance of `spender` over ``owner``'s tokens,
     * given ``owner``'s signed approval.
     *
     * IMPORTANT: The same issues {IERC20-approve} has related to transaction
     * ordering also applies here.
     *
     * Emits an {Approval} event.
     *
     * Requirements:
     *
     * - `spender` cannot be the zero address.
     * - `deadline` must be a timestamp in the future.
     * - `v`, `r` and `s` must be a valid `secp256k1` signature from `owner`
     * over the EIP712-formatted function arguments.
     * - the signature must use ``owner``'s current nonce (see {nonces}).
     *
     * For more information on the signature format, see the
     * https://eips.ethereum.org/EIPS/eip-2612#specification[relevant EIP
     * section].
     *
     * CAUTION: See Security Considerations above.
     */
    function permit(
        address owner,
        address spender,
        uint256 value,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external;

    /**
     * @dev Returns the current nonce for `owner`. This value must be
     * included whenever a signature is generated for {permit}.
     *
     * Every successful call to {permit} increases ``owner``'s nonce by one. This
     * prevents a signature from being used multiple times.
     */
    function nonces(address owner) external view returns (uint256);

    /**
     * @dev Returns the domain separator used in the encoding of the signature for {permit}, as defined by {EIP712}.
     */
    // solhint-disable-next-line func-name-mixedcase
    function DOMAIN_SEPARATOR() external view returns (bytes32);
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
// FILE: lib/openzeppelin-contracts/contracts/access/AccessControl.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.6.0) (access/AccessControl.sol)

pragma solidity ^0.8.20;

import {IAccessControl} from "./IAccessControl.sol";
import {Context} from "../utils/Context.sol";
import {ERC165} from "../utils/introspection/ERC165.sol";

/**
 * @dev Contract module that allows children to implement role-based access
 * control mechanisms. This is a lightweight version that doesn't allow enumerating role
 * members except through off-chain means by accessing the contract event logs. Some
 * applications may benefit from on-chain enumerability, for those cases see
 * {AccessControlEnumerable}.
 *
 * Roles are referred to by their `bytes32` identifier. These should be exposed
 * in the external API and be unique. The best way to achieve this is by
 * using `public constant` hash digests:
 *
 * ```solidity
 * bytes32 public constant MY_ROLE = keccak256("MY_ROLE");
 * ```
 *
 * Roles can be used to represent a set of permissions. To restrict access to a
 * function call, use {hasRole}:
 *
 * ```solidity
 * function foo() public {
 *     require(hasRole(MY_ROLE, msg.sender));
 *     ...
 * }
 * ```
 *
 * Roles can be granted and revoked dynamically via the {grantRole} and
 * {revokeRole} functions. Each role has an associated admin role, and only
 * accounts that have a role's admin role can call {grantRole} and {revokeRole}.
 *
 * By default, the admin role for all roles is `DEFAULT_ADMIN_ROLE`, which means
 * that only accounts with this role will be able to grant or revoke other
 * roles. More complex role relationships can be created by using
 * {_setRoleAdmin}.
 *
 * WARNING: The `DEFAULT_ADMIN_ROLE` is also its own admin: it has permission to
 * grant and revoke this role. Extra precautions should be taken to secure
 * accounts that have been granted it. We recommend using {AccessControlDefaultAdminRules}
 * to enforce additional security measures for this role.
 */
abstract contract AccessControl is Context, IAccessControl, ERC165 {
    struct RoleData {
        mapping(address account => bool) hasRole;
        bytes32 adminRole;
    }

    mapping(bytes32 role => RoleData) private _roles;

    bytes32 public constant DEFAULT_ADMIN_ROLE = 0x00;

    /**
     * @dev Modifier that checks that an account has a specific role. Reverts
     * with an {AccessControlUnauthorizedAccount} error including the required role.
     */
    modifier onlyRole(bytes32 role) {
        _checkRole(role);
        _;
    }

    /// @inheritdoc ERC165
    function supportsInterface(bytes4 interfaceId) public view virtual override returns (bool) {
        return interfaceId == type(IAccessControl).interfaceId || super.supportsInterface(interfaceId);
    }

    /**
     * @dev Returns `true` if `account` has been granted `role`.
     */
    function hasRole(bytes32 role, address account) public view virtual returns (bool) {
        return _roles[role].hasRole[account];
    }

    /**
     * @dev Reverts with an {AccessControlUnauthorizedAccount} error if `_msgSender()`
     * is missing `role`. Overriding this function changes the behavior of the {onlyRole} modifier.
     */
    function _checkRole(bytes32 role) internal view virtual {
        _checkRole(role, _msgSender());
    }

    /**
     * @dev Reverts with an {AccessControlUnauthorizedAccount} error if `account`
     * is missing `role`.
     */
    function _checkRole(bytes32 role, address account) internal view virtual {
        if (!hasRole(role, account)) {
            revert AccessControlUnauthorizedAccount(account, role);
        }
    }

    /**
     * @dev Returns the admin role that controls `role`. See {grantRole} and
     * {revokeRole}.
     *
     * To change a role's admin, use {_setRoleAdmin}.
     */
    function getRoleAdmin(bytes32 role) public view virtual returns (bytes32) {
        return _roles[role].adminRole;
    }

    /**
     * @dev Grants `role` to `account`.
     *
     * If `account` had not been already granted `role`, emits a {RoleGranted}
     * event.
     *
     * Requirements:
     *
     * - the caller must have ``role``'s admin role.
     *
     * May emit a {RoleGranted} event.
     */
    function grantRole(bytes32 role, address account) public virtual onlyRole(getRoleAdmin(role)) {
        _grantRole(role, account);
    }

    /**
     * @dev Revokes `role` from `account`.
     *
     * If `account` had been granted `role`, emits a {RoleRevoked} event.
     *
     * Requirements:
     *
     * - the caller must have ``role``'s admin role.
     *
     * May emit a {RoleRevoked} event.
     */
    function revokeRole(bytes32 role, address account) public virtual onlyRole(getRoleAdmin(role)) {
        _revokeRole(role, account);
    }

    /**
     * @dev Revokes `role` from the calling account.
     *
     * Roles are often managed via {grantRole} and {revokeRole}: this function's
     * purpose is to provide a mechanism for accounts to lose their privileges
     * if they are compromised (such as when a trusted device is misplaced).
     *
     * If the calling account had been revoked `role`, emits a {RoleRevoked}
     * event.
     *
     * Requirements:
     *
     * - the caller must be `callerConfirmation`.
     *
     * May emit a {RoleRevoked} event.
     */
    function renounceRole(bytes32 role, address callerConfirmation) public virtual {
        if (callerConfirmation != _msgSender()) {
            revert AccessControlBadConfirmation();
        }

        _revokeRole(role, callerConfirmation);
    }

    /**
     * @dev Sets `adminRole` as ``role``'s admin role.
     *
     * Emits a {RoleAdminChanged} event.
     */
    function _setRoleAdmin(bytes32 role, bytes32 adminRole) internal virtual {
        bytes32 previousAdminRole = getRoleAdmin(role);
        _roles[role].adminRole = adminRole;
        emit RoleAdminChanged(role, previousAdminRole, adminRole);
    }

    /**
     * @dev Attempts to grant `role` to `account` and returns a boolean indicating if `role` was granted.
     *
     * Internal function without access restriction.
     *
     * May emit a {RoleGranted} event.
     */
    function _grantRole(bytes32 role, address account) internal virtual returns (bool) {
        if (!hasRole(role, account)) {
            _roles[role].hasRole[account] = true;
            emit RoleGranted(role, account, _msgSender());
            return true;
        } else {
            return false;
        }
    }

    /**
     * @dev Attempts to revoke `role` from `account` and returns a boolean indicating if `role` was revoked.
     *
     * Internal function without access restriction.
     *
     * May emit a {RoleRevoked} event.
     */
    function _revokeRole(bytes32 role, address account) internal virtual returns (bool) {
        if (hasRole(role, account)) {
            _roles[role].hasRole[account] = false;
            emit RoleRevoked(role, account, _msgSender());
            return true;
        } else {
            return false;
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
// FILE: src/interfaces/ILiquidityImplementation.sol
// ============================================================
// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.28;

/// @title  ILiquidityImplementation
/// @notice Interface every liquidity adapter must satisfy to be registered in
///         SwapWizardLiquidityRouter. Adapters are invoked by the Router via
///         `delegatecall`, so they MUST keep their own storage empty: all
///         state visible at runtime is the Router's (see LiquidityRouterStorage).
///
/// @dev    Mirrors the IDexImplementation pattern used by SwapWizardCore:
///         append-only registry, delegatecall dispatch, zero declared storage,
///         immutable-only per-chain config.
///
///         The `execData` blob is opaque to the Router. Each adapter decides
///         its own encoding — pool discriminators (fee tier, tick spacing,
///         pool address), tick range for concentrated liquidity, position
///         identifiers for removal, slippage guards, etc.
///
///         All invariants from IDexImplementation apply equally here:
///           * Zero declared storage (immutable / constant only)
///           * No SELFDESTRUCT
///           * External calls only (never delegatecall from within an adapter)
///           * Approval cache via LiquidityRouterStorage.layout().approved
interface ILiquidityImplementation {
    /// @notice Stable tag identifying the adapter family. Examples:
    ///         "UNIV3", "SLIPSTREAM", "UNIV4", "CURVE", "BAL_V2", "BAL_V3",
    ///         "ALGEBRA", "FLUID".
    /// @dev    Returned from a pure function so the off-chain picker can read
    ///         it without a state call. Each concrete adapter hardcodes its
    ///         own value.
    function kind() external pure returns (bytes32);

    /// @notice Add liquidity to a pool managed by this adapter.
    /// @dev    Invoked by the Router via `delegatecall`. Tokens are assumed
    ///         to already sit in `address(this)` (the Router). The adapter
    ///         is responsible for approving the target position manager /
    ///         pool (using the shared approval cache in LiquidityRouterStorage)
    ///         and delivering the position (NFT or LP token) to `recipient`.
    ///
    ///         Unused tokens (desired minus used) remain in `address(this)`;
    ///         the Router refunds them to the caller.
    ///
    /// @param  token0         First token of the pair (sorted, address-ascending).
    /// @param  token1         Second token of the pair (sorted).
    /// @param  amount0Desired Maximum amount of token0 to deposit.
    /// @param  amount1Desired Maximum amount of token1 to deposit.
    /// @param  recipient      Receives the minted position (NFT / LP token).
    /// @param  deadline       Timestamp after which the call must revert.
    /// @param  execData       Adapter-specific parameters: pool identity
    ///                        (fee, tickSpacing, poolAddress), tick range,
    ///                        slippage guards (amount0Min, amount1Min), etc.
    /// @return positionId     NFT tokenId for concentrated-liquidity DEXes,
    ///                        or 0 for fungible LP tokens.
    /// @return amount0Used    Actual token0 consumed by the pool.
    /// @return amount1Used    Actual token1 consumed by the pool.
    function addLiquidity(
        address token0,
        address token1,
        uint256 amount0Desired,
        uint256 amount1Desired,
        address recipient,
        uint256 deadline,
        bytes calldata execData
    ) external payable returns (uint256 positionId, uint256 amount0Used, uint256 amount1Used);

    /// @notice Remove liquidity from a position and collect underlying tokens
    ///         to `recipient` (typically `address(this)` so the Router can
    ///         swap them to the user's desired output token).
    /// @dev    For NFT-based positions (V3, V4, Slipstream, Algebra), the
    ///         Router must be approved as operator on the position manager
    ///         before this call. The adapter runs via delegatecall, so
    ///         `address(this)` is the Router — and the user must have
    ///         approved the Router for the position.
    ///
    /// @param  recipient      Receives the underlying tokens.
    /// @param  deadline       Timestamp after which the call must revert.
    /// @param  execData       Adapter-specific parameters: position identifier
    ///                        (tokenId for V3, pool+amount for Curve), liquidity
    ///                        amount to remove, slippage guards, etc.
    /// @return token0         First underlying token collected.
    /// @return token1         Second underlying token collected.
    /// @return amount0        Token0 received (includes accrued fees).
    /// @return amount1        Token1 received (includes accrued fees).
    function removeLiquidity(
        address recipient,
        uint256 deadline,
        bytes calldata execData
    ) external payable returns (address token0, address token1, uint256 amount0, uint256 amount1);
}



// ============================================================
// FILE: src/SwapWizardCore.sol
// ============================================================
// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.28;

//
//
//                                                               ***#
//                                                            #=*@@@@#+*
//                                                          @-+%@@@@@@%#+=@                                             =
//                                                         +=%@@@%@@@@@@%#+-#                                          +*
//                                                       @-++=---*#*@@@@@@%#--                                       #::.--
//                                                      *-#      +-@@@@@@%@@%*:#                                    -*=::.:+
//                                                               =*+%@@@%*+***+::*                                -   *+::-*    :.-
//                                                              %-*+#@@@@@%#*+-::.+                      -:.:::-             - --=
//                                                              =:#%##%@@@@@@%%##*++++==-=*%            -.:..::-:-  -::----------- -
//                                                             *-=*#%@@@@@@@@@@#*+=---===++++=-*        =.-:..::-:=------------=---=-
//                                                          %-:=#%@@@@%#==+#%@@@@@@@@@@@@@@@#-+         #---:..:-:=----------=::-::-:-
//                                                      %=:=*+=-=*%@@@@@@@@@@@@@@+@@@@@@@+*%             **::::::+------------.::...:--
//                                                    =.-#%@@@@@@@@@*%@@@@@@@@@@@+@@##@@                   =++=*--------::---+:--:..:-:=
//                                                   #-=#%@@@@@@@@@@#@*%@@@@@@@@@-%                            =------::..::--+:---::-.+
//                                                   #+=----=+*%@@@@+@@@@@@@@@%%%=                            ==-----::....:---++--::=#
//                                              :-+=-=--=+*#%%%%*=#@+%@@@@@@@%%%*%                       #=:::= -----:......:-----==
//                                             + +-:--=+*####***@@@*+@@@@@@@#%%#-                         *::.:-=----:.....:-------     -
//                               *=+   *+===+*+=-:==+##%%%%%@@@@%#%@@#+@@@@@@%@%#-#                        #*-::=-----...::--:---==
//                            +=    *+-======:=-:=*###%-.-+###@@@@@@%@@*#@@@@%@@#-==                         +*= =----.:-----------
//                              #+++++=++==-.:=**####.:::-=#@@@@@@@@@@@@@*@@@@@%+**:*=*                       =   ---.---------:::=
//                                 +#****+=++=**+*%#-%**%@@@%#@@@%@@@@@@@@@#@@@#%*+%+=-*                        =  +:========:...=+
//                                 #+===++=****##  +*=%%%@@@@@@%%@@@%%@@@@@#++-#%@##*=*+@                         #-=      =::::*#
//                                     +***+#     %-+%%%@@@@@@@@@@@%@@@@@@@*%%**@%#+#@#*-%                       #**#      #++##%
//                                               %:+##%%@@@@@@@@@@@@@@@@@@@@%#%@@@@@%#%#*=@                     *++#
//                                              *.**=#%@@@@@@@@@@@@@@@@@@@@@@%%%%%@@@#%#%#=%       +           #+#%
//                                             #:+:*#%@@@@@@@@@@@@@@@@@%+..........:+%%%%%#+#+=....=          @*%%
//                                            +.:+#%%@@@%@@@@@@@@@@%+:::::::::......:%@+...........*      +=+==%++#
//                                          *::+++#%%#%@@@@@@@@@@#------:::::::::..:%@@@#:........:*+++=+=%%@%#*+@
//                                        #-.-+*###%@@@#@@@@@@@%-===-----::-=++=-:.#@@@@%:........*#=*=%#%%@*####
//                                      *:--:=+++*%@@@@@@@@@@@*-=====--=%@@@@@@@@@@@@@@=.........:%##+@@@@@*%%%%
//                                 ++*=:-=:-+***#%%%@@@@@@@@@+=+====-+@@@@@@@@@@@@@@@*::::::.+::.=%%#*@@@%*%%%@
//                              **+==:--=#::=**#%@%@@@%@@@@@#=++===:%@@@@@@@@@@@@@@#:::::::+%@%*:*@%%#@@@*@%%
//                +==++====-==---=+++:*#:-%@%++%@@@@@@%%@@@%-++++=-@@@@@@@@@@@@@@%:-----:=@@@@@@@@@%#%@@#%%%
//         ===+=       #%#*   **=+==*#+*@@@=%@@%#@@@%@#@@@@#+++++-#@@@@@@@@@@@@%=-------%@@@@@@@@@@@#@@#@%%@
//           #+**++=++* *+++++*=+**#%+%%*=+#%@@@%%@@%@#@@@@++++++=@@@@@@@@@@@@+-==----#@@@@@%*=..=@@#@@%%@
//                #**++++******#%%%%#-+#%@##%%@@@*@@#%%@@@@=++++++@@@@@@@@@@+-=====-#@@@@@@=:::::-@@%@@%%
//                    @%%#%%@%%####%*%@@@@*#%@@@@*@%#%@@@@@+++++++@@@@@@@@*-++===-*@@@@@@@@*:--::=@@%@@#@
//               ##*#%**#*#**%%%%@%-%%@@@%*#@@@@%%@##%@@@@@*+++++-@@@@@@#-+++++=+@@@@@@@@@@+-----+@@%@%@
//                               @%*#%%%@@%@@@@@#%**@@@@@@@%--*%@@@@@@%-++++++=@@@@@@@@@@@@:-----*@@@%%
//                             %*%%+##%%%@@@@@@##*#@@@@%%@@@@@@@@@@@@=***+++=%@@@@@@@@@@@@+=====:@@@%%
//                         %%#%%@ %@@@%%@@%#%%*+#@@@@@%%@@@@%@@@@@@=+****+=%@@@@@@@@@@@@@=======%@@%@
//                  **%***#%@  ###%@%@@@#+*##*%@@@@@#%%@@@@#+=%@@++*****=*@@@@@@@@@@@@@#-++++==*@@@
//                #%@       #**%%%%@@@=+#@@%**#@@@%*%#@@@@@+**+-=*****+*@@@@@@@@@@@@@*=++++++=*%%@
//                      **##%%  %%%#*@*=+*##*@@@@####@@@@@%-********++@@@@++#%%%*+=+******++-%@%@
//                           %%#-+*#=+#%@%%@@@@#*##@@@@@@@+********=%@@@@+****************=%@%%%
//                        #*+*#+-%%##*%@@@@@@*+##@@@@@@@@@=*********-@@@=**************+=@@@%@@
//                 *+===**++#%%%##**%@@@@@@*###%@@@%%@@@@*+*****+=*@@@@@*=*********+=#@@@@%*@@
//                           % @@@%%%@@@@*=##@@@@%@@@@@@@-++*@@@@@@@@@@@@@@@@@@@@@@@@@@@@#%@
//                       ##*%%##@  %% ###*%@%#@@@@@@@@#@@%@@@@@@@@@@@@@@@@@@@@%#**#@%**#%@@
//                                  %##%%% %#%@@@@@@*##%@@@@@@@@@@%%@@@@@@@+*#%%@@*#%%%@
//                               %*##@    %++++===*%%@@@*++***+%@@*++**##*===+@@@%##
//                                       @-#% @@@%*#@@%%%%@@@*=--==+*@@*##%%%%%%%@@
//                                      % @**++*%%*#%##*#%@@%###%%%%*+*#%%@ @@   @
//                                          @@%#**#%  @#*####%%@  @@@@@
//                                                               #%@
//                                                             @
//                                                             @
//

// ╔════════════════════════════════════════════════════════════════════════════╗
// ║                   SwapWizard.xyz - SwapWizardCore                          ║
// ╠════════════════════════════════════════════════════════════════════════════╣
// ║  Owner  : DeFiRe Labs — https://defire.business                            ║
// ║  Author : Carlos Mayorga — https://github.com/cmayorga/                    ║
// ║  License: BUSL-1.1 (expires 2036-02-08)                                    ║
// ╚════════════════════════════════════════════════════════════════════════════╝

import {IERC20}          from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Permit}    from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Permit.sol";
import {SafeERC20}       from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AccessControl}   from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

import {IDexImplementation} from "./interfaces/IDexImplementation.sol";
import {IWETH}              from "./interfaces/IWETH.sol";
import {SwapWizardStorage}  from "./libraries/SwapWizardStorage.sol";

/*
 * REVERT CODES (R{x}):
 * R1  - Zero address not allowed
 * R2  - Affiliate code mismatch: tx.origin must equal affiliateCode for zero-fee affiliates
 * R3  - (removed — unregistered affiliates now fall back to treasury fee)
 * R4  - Cannot remove non-existent affiliate
 * R5  - Zero amount
 * R6  - Same token (tokenIn == tokenOut)
 * R7  - DEX index out of bounds
 * R8  - DEX is disabled
 * R9  - Implementation is not a contract
 * R10 - Empty name not allowed
 * R11 - Invalid msg.value
 * R12 - Deadline expired
 * R13 - Slippage too high (> 100%)
 * R14 - No route found (delegatecall returned empty data)
 * R15 - ETH transfer failed
 *
 * ERROR CODES (E{x}):
 * E1  - Combined affiliate fees exceed MAX_TOTAL_FEE_BPS
 * E2  - Fee too high (>= BPS_DENOM)
 */

contract SwapWizardCore is AccessControl, ReentrancyGuard {
    using SafeERC20 for IERC20;

    // ── Sentinels / constants ────────────────────────────────────────────────
    /// @notice Used in place of an ERC20 address to denote the chain's native
    ///         coin. The Core wraps it into WETH before dispatching, and
    ///         unwraps on the output side if `tokenOut == NATIVE`.
    address public constant NATIVE = address(0);

    /// @notice Slippage / fee denominator. `slippageBps = 50` means 0.50 %.
    uint256 public constant BPS_DENOM = 10_000;

    /// @notice Precision scalar for the off-chain exchange rate packed into
    ///         `execData`.  rate = expectedOut * RATE_PRECISION / expectedIn.
    uint256 internal constant RATE_PRECISION = 1e18;

    /// @notice Default protocol fee applied to senders not in the whitelist.
    ///         0.05 % — bootstrap value, mutable via `setTreasuryFee`.
    uint16  public constant DEFAULT_TREASURY_FEE_BPS = 10;

    // ── Roles ────────────────────────────────────────────────────────────────
    bytes32 public constant ADMIN_ROLE     = keccak256("ADMIN_ROLE");
    bytes32 public constant EMERGENCY_ROLE = keccak256("EMERGENCY_ROLE");

    // ── Immutable per-chain config ───────────────────────────────────────────
    IWETH public immutable WETH;

    /// @notice Maximum combined affiliate fee (ourFee + theirFee) in bps.
    uint16 public constant MAX_TOTAL_FEE_BPS = 50;

    /// @notice Slippage tolerance (1 %) applied to fee-conversion swaps.
    uint16 internal constant FEE_CONVERSION_SLIPPAGE_BPS = 100;

    // ── Events ───────────────────────────────────────────────────────────────
    event DexAdded(uint256 indexed idx, address indexed impl, bytes32 kind, string name);
    event DexUpdated(uint256 indexed idx, address indexed oldImpl, address indexed newImpl);
    event DexEnabledChanged(uint256 indexed idx, bool enabled);
    event SwapExecuted(
        uint256 indexed dexIdx,
        address indexed impl,
        address indexed caller,
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 amountOut // net received by caller, after protocol fee
    );
    event TreasuryAddressChanged(address indexed oldTreasury, address indexed newTreasury);
    event TreasuryFeeChanged(uint16 oldBps, uint16 newBps);
    event AffiliateAdded(address indexed account, uint16 ourFee, uint16 theirFee);
    event AffiliateRemoved(address indexed account);
    event ApprovalRevoked(address indexed token, address indexed spender);
    event FundsRescued(address indexed token, address indexed to, uint256 amount);
    event FeeTaken(
        address indexed caller,
        address indexed token,
        uint256 amount,
        uint16  feeBps
    );
    event AffiliateNotFound(address indexed affiliateCode);
    event AffiliateFeeTaken(
        address indexed affiliate,
        address indexed token,
        uint256 ourAmount,
        uint256 theirAmount,
        uint16  ourFee,
        uint16  theirFee
    );
    event FeeConverted(
        address indexed fromToken,
        address indexed toToken,
        uint256 fromAmount,
        uint256 toAmount
    );

    // ═════════════════════════════════════════════════════════════════════════
    //  Constructor
    // ═════════════════════════════════════════════════════════════════════════
    /// @param weth_      Canonical wrapped-native ERC-20 for this chain.
    /// @param admin_     Holder of ADMIN_ROLE + DEFAULT_ADMIN_ROLE (multisig).
    /// @param emergency_ Holder of EMERGENCY_ROLE (circuit-breaker signer).
    /// @param treasury_      Initial fee recipient. May be `address(0)` to launch
    ///                   with fees disabled — the admin can set a real treasury
    ///                   later via `setTreasuryAddress`.
    constructor(address weth_, address admin_, address emergency_, address treasury_) {
        require(weth_ != address(0) && admin_ != address(0) && emergency_ != address(0), "R1");
        WETH = IWETH(weth_);
        _grantRole(DEFAULT_ADMIN_ROLE, admin_);
        _grantRole(ADMIN_ROLE, admin_);
        _grantRole(EMERGENCY_ROLE, emergency_);

        SwapWizardStorage.Layout storage $ = SwapWizardStorage.layout();
        $.treasuryAddress = treasury_;
        $.treasuryFeeBps  = DEFAULT_TREASURY_FEE_BPS;
        emit TreasuryAddressChanged(address(0), treasury_);
        emit TreasuryFeeChanged(0, DEFAULT_TREASURY_FEE_BPS);
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Admin — registry mutations
    // ═════════════════════════════════════════════════════════════════════════

    /// @notice Append a DEX adapter to the registry. Index is permanent.
    function addDex(address impl, bytes32 kind_, string calldata name_)
        external
        onlyRole(ADMIN_ROLE)
        returns (uint256 idx)
    {
        require(impl != address(0), "R1");
        require(impl.code.length != 0, "R9");
        require(bytes(name_).length != 0, "R10");
        SwapWizardStorage.Layout storage $ = SwapWizardStorage.layout();
        idx = $.dexes.length;
        $.dexes.push(SwapWizardStorage.DexEntry({impl: impl, kind: kind_, name: name_, enabled: true}));
        emit DexAdded(idx, impl, kind_, name_);
    }

    /// @notice Replace the implementation of an existing DEX, keeping its index, kind, and name.
    function updateDex(uint256 idx, address newImpl) external onlyRole(ADMIN_ROLE) {
        require(newImpl != address(0), "R1");
        require(newImpl.code.length != 0, "R9");
        SwapWizardStorage.Layout storage $ = SwapWizardStorage.layout();
        require(idx < $.dexes.length, "R7");
        address oldImpl = $.dexes[idx].impl;
        $.dexes[idx].impl = newImpl;
        emit DexUpdated(idx, oldImpl, newImpl);
    }

    /// @notice Pause/unpause a DEX without shifting its index.
    function setDexEnabled(uint256 idx, bool enabled_) external onlyRole(EMERGENCY_ROLE) {
        SwapWizardStorage.Layout storage $ = SwapWizardStorage.layout();
        require(idx < $.dexes.length, "R7");
        $.dexes[idx].enabled = enabled_;
        emit DexEnabledChanged(idx, enabled_);
    }

    /// @notice Revoke a previously cached infinite approval. Use in emergency
    ///         if a downstream router is compromised. Resets the lazy-approval
    ///         cache so the next swap will re-approve (or not, if the spender
    ///         has been removed from the registry).
    function revokeApproval(address token_, address spender_) external onlyRole(ADMIN_ROLE) {
        require(token_ != address(0) && spender_ != address(0), "R1");
        SwapWizardStorage.Layout storage $ = SwapWizardStorage.layout();
        $.approved[spender_][token_] = false;
        IERC20(token_).forceApprove(spender_, 0);
        emit ApprovalRevoked(token_, spender_);
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Emergency — fund recovery
    // ═════════════════════════════════════════════════════════════════════════

    /// @notice Retrieve tokens accidentally sent to this contract.
    /// @param token ERC-20 to retrieve (use WETH address to rescue wrapped native).
    /// @param amount Amount to retrieve.
    /// @param to Recipient address.
    function rescueFunds(IERC20 token, uint256 amount, address to) external onlyRole(EMERGENCY_ROLE) {
        require(address(token) != address(0), "R1");
        require(to != address(0), "R1");
        require(amount != 0, "R5");
        token.safeTransfer(to, amount);
        emit FundsRescued(address(token), to, amount);
    }

    /// @notice Retrieve native ETH accidentally sent to this contract.
    /// @param amount Amount of ETH to retrieve.
    /// @param to Recipient address.
    function rescueETH(uint256 amount, address to) external onlyRole(EMERGENCY_ROLE) {
        require(to != address(0), "R1");
        require(amount != 0, "R5");
        (bool ok, ) = to.call{value: amount}("");
        require(ok, "R15");
        emit FundsRescued(NATIVE, to, amount);
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Admin — fee configuration
    // ═════════════════════════════════════════════════════════════════════════

    /// @notice Update the protocol-fee recipient. Setting `treasury_ == address(0)`
    ///         disables all fee collection (bps values are retained but never
    ///         applied while the treasury is zero).
    function setTreasuryAddress(address treasury_) external onlyRole(ADMIN_ROLE) {
        SwapWizardStorage.Layout storage $ = SwapWizardStorage.layout();
        address old = $.treasuryAddress;
        $.treasuryAddress = treasury_;
        emit TreasuryAddressChanged(old, treasury_);
    }

    /// @notice Update the default fee bps applied when no affiliate code is used.
    ///         Reverts on `feeBps_ >= BPS_DENOM` (structural invariant).
    function setTreasuryFee(uint16 feeBps_) external onlyRole(ADMIN_ROLE) {
        require(feeBps_ < uint16(BPS_DENOM), "E2");
        SwapWizardStorage.Layout storage $ = SwapWizardStorage.layout();
        uint16 old = $.treasuryFeeBps;
        $.treasuryFeeBps = feeBps_;
        emit TreasuryFeeChanged(old, feeBps_);
    }

    /// @notice Register (or update) an affiliate with configurable fee split.
    ///         `ourFee` goes to treasury, `theirFee` goes to the affiliate address.
    ///         Setting both to 0 creates a zero-fee entry (only usable by the
    ///         affiliate EOA itself — enforced by the R2 anti-exploit check).
    function addToWhitelist(address account, uint16 ourFee, uint16 theirFee)
        external
        onlyRole(ADMIN_ROLE)
    {
        require(account != address(0), "R1");
        require(ourFee + theirFee <= MAX_TOTAL_FEE_BPS, "E1");
        SwapWizardStorage.Layout storage $ = SwapWizardStorage.layout();
        if (!$.affiliates[account].exists) {
            $.affiliateList.push(account);
        }
        $.affiliates[account] = SwapWizardStorage.Affiliate({
            ourFee: ourFee,
            theirFee: theirFee,
            exists: true
        });
        emit AffiliateAdded(account, ourFee, theirFee);
    }

    /// @notice Remove an affiliate entry. The address will revert with R3
    ///         if used as affiliateCode on subsequent swaps.
    function removeFromWhitelist(address account) external onlyRole(ADMIN_ROLE) {
        SwapWizardStorage.Layout storage $ = SwapWizardStorage.layout();
        require($.affiliates[account].exists, "R4");
        delete $.affiliates[account];
        uint256 len = $.affiliateList.length;
        for (uint256 i; i < len; ++i) {
            if ($.affiliateList[i] == account) {
                $.affiliateList[i] = $.affiliateList[len - 1];
                $.affiliateList.pop();
                break;
            }
        }
        emit AffiliateRemoved(account);
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Views
    // ═════════════════════════════════════════════════════════════════════════

    function dexCount() external view returns (uint256) {
        return SwapWizardStorage.layout().dexes.length;
    }

    function getDex(uint256 idx)
        external
        view
        returns (address impl, bytes32 kind_, string memory name_, bool enabled_)
    {
        SwapWizardStorage.Layout storage $ = SwapWizardStorage.layout();
        require(idx < $.dexes.length, "R7");
        SwapWizardStorage.DexEntry storage d = $.dexes[idx];
        return (d.impl, d.kind, d.name, d.enabled);
    }

    function treasuryAddress() external view returns (address) {
        return SwapWizardStorage.layout().treasuryAddress;
    }

    function treasuryFeeBps() external view returns (uint16) {
        return SwapWizardStorage.layout().treasuryFeeBps;
    }

    function affiliates(address account) external view returns (uint16 ourFee, uint16 theirFee, bool exists) {
        SwapWizardStorage.Affiliate storage a = SwapWizardStorage.layout().affiliates[account];
        return (a.ourFee, a.theirFee, a.exists);
    }

    function affiliateList(uint256 idx) external view returns (address) {
        return SwapWizardStorage.layout().affiliateList[idx];
    }

    function affiliateCount() external view returns (uint256) {
        return SwapWizardStorage.layout().affiliateList.length;
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Quote — off-chain via staticcall (returns *net* amounts)
    // ═════════════════════════════════════════════════════════════════════════

    /// @notice Quote the NET amount out (after protocol fee) for `amountIn`.
    ///         The returned `execData` replays the exact route on-chain.
    function quoteExactIn(address tokenIn, address tokenOut, uint256 amountIn, uint256 dexIdx, address affiliateCode)
        external
        returns (uint256 amountOut, bytes memory execData)
    {
        (address effIn, address effOut) = _effective(tokenIn, tokenOut);
        address impl = _activeImpl(dexIdx);
        uint256 gross;
        (gross, execData) = _delegateQuoteExactIn(impl, effIn, effOut, amountIn, "");
        uint16 feeBps = _resolveFeeBps(affiliateCode);
        amountOut = gross - (gross * feeBps) / BPS_DENOM;
    }

    /// @notice Quote with pre-built `execDataIn` (for adapters that need
    ///         off-chain pool discovery, e.g. Balancer).
    function quoteExactIn(
        address tokenIn, address tokenOut, uint256 amountIn, uint256 dexIdx,
        bytes calldata execDataIn, address affiliateCode
    ) external returns (uint256 amountOut, bytes memory execData) {
        (address effIn, address effOut) = _effective(tokenIn, tokenOut);
        address impl = _activeImpl(dexIdx);
        uint256 gross;
        (gross, execData) = _delegateQuoteExactIn(impl, effIn, effOut, amountIn, execDataIn);
        uint16 feeBps = _resolveFeeBps(affiliateCode);
        amountOut = gross - (gross * feeBps) / BPS_DENOM;
    }

    /// @notice Quote the gross amount IN (including protocol fee) for `amountOut`.
    function quoteExactOut(address tokenIn, address tokenOut, uint256 amountOut, uint256 dexIdx, address affiliateCode)
        external
        returns (uint256 amountIn, bytes memory execData)
    {
        (address effIn, address effOut) = _effective(tokenIn, tokenOut);
        address impl = _activeImpl(dexIdx);
        (amountIn, execData) = _delegateQuoteExactOut(impl, effIn, effOut, amountOut, "");
        uint16 feeBps = _resolveFeeBps(affiliateCode);
        amountIn = _grossUp(amountIn, feeBps);
    }

    /// @notice Quote exactOut with pre-built `execDataIn`.
    function quoteExactOut(
        address tokenIn, address tokenOut, uint256 amountOut, uint256 dexIdx,
        bytes calldata execDataIn, address affiliateCode
    ) external returns (uint256 amountIn, bytes memory execData) {
        (address effIn, address effOut) = _effective(tokenIn, tokenOut);
        address impl = _activeImpl(dexIdx);
        (amountIn, execData) = _delegateQuoteExactOut(impl, effIn, effOut, amountOut, execDataIn);
        uint16 feeBps = _resolveFeeBps(affiliateCode);
        amountIn = _grossUp(amountIn, feeBps);
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Swap — single-route execution
    // ═════════════════════════════════════════════════════════════════════════

    function swapExactIn(
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 slippageBps,
        uint256 deadline,
        uint256 dexIdx,
        bytes calldata execData,
        address affiliateCode
    ) external payable nonReentrant returns (uint256 amountOut) {
        amountOut = _executeSwapExactIn(tokenIn, tokenOut, amountIn, slippageBps, deadline, dexIdx, execData, affiliateCode, "");
    }

    function swapExactIn(
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 slippageBps,
        uint256 deadline,
        uint256 dexIdx,
        bytes calldata execData,
        address affiliateCode,
        bytes calldata feeSwapData
    ) external payable nonReentrant returns (uint256 amountOut) {
        amountOut = _executeSwapExactIn(tokenIn, tokenOut, amountIn, slippageBps, deadline, dexIdx, execData, affiliateCode, feeSwapData);
    }

    function _executeSwapExactIn(
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 slippageBps,
        uint256 deadline,
        uint256 dexIdx,
        bytes memory execData,
        address affiliateCode,
        bytes memory feeSwapData
    ) internal returns (uint256 amountOut) {
        _validateCommon(tokenIn, tokenOut, amountIn, slippageBps, deadline);

        (address effIn, address effOut, bool nativeIn, bool nativeOut) = _normalize(tokenIn, tokenOut);
        _pullInbound(effIn, amountIn, nativeIn);

        uint256 gross;
        {
            address impl = _activeImpl(dexIdx);
            (uint256 rate, bytes memory routeData) = abi.decode(execData, (uint256, bytes));
            require(rate != 0, "R14");
            uint256 minOut = amountIn * rate / RATE_PRECISION * (BPS_DENOM - slippageBps) / BPS_DENOM;

            gross = _delegateSwapExactIn(
                impl, effIn, effOut, amountIn, minOut, address(this), deadline, routeData
            );
        }

        amountOut = _takeFeeAndSplit(effOut, gross, nativeOut, affiliateCode, deadline, feeSwapData);

        emit SwapExecuted(dexIdx, _activeImpl(dexIdx), msg.sender, tokenIn, tokenOut, amountIn, amountOut);
    }

    function swapExactOut(
        address tokenIn,
        address tokenOut,
        uint256 amountOut,
        uint256 slippageBps,
        uint256 deadline,
        uint256 dexIdx,
        bytes calldata execData,
        address affiliateCode
    ) external payable nonReentrant returns (uint256 amountInSpent) {
        amountInSpent = _executeSwapExactOut(tokenIn, tokenOut, amountOut, slippageBps, deadline, dexIdx, execData, affiliateCode, "");
    }

    function swapExactOut(
        address tokenIn,
        address tokenOut,
        uint256 amountOut,
        uint256 slippageBps,
        uint256 deadline,
        uint256 dexIdx,
        bytes calldata execData,
        address affiliateCode,
        bytes calldata feeSwapData
    ) external payable nonReentrant returns (uint256 amountInSpent) {
        amountInSpent = _executeSwapExactOut(tokenIn, tokenOut, amountOut, slippageBps, deadline, dexIdx, execData, affiliateCode, feeSwapData);
    }

    function _executeSwapExactOut(
        address tokenIn,
        address tokenOut,
        uint256 amountOut,
        uint256 slippageBps,
        uint256 deadline,
        uint256 dexIdx,
        bytes memory execData,
        address affiliateCode,
        bytes memory feeSwapData
    ) internal returns (uint256 amountInSpent) {
        _validateCommon(tokenIn, tokenOut, amountOut, slippageBps, deadline);

        (address effIn, address effOut, bool nativeIn, bool nativeOut) = _normalize(tokenIn, tokenOut);
        uint16 totalFeeBps = _resolveFeeBps(affiliateCode);

        {
            address impl = _activeImpl(dexIdx);
            (uint256 rate, bytes memory routeData) = abi.decode(execData, (uint256, bytes));
            require(rate != 0, "R14");
            uint256 maxIn = _grossUp(amountOut * rate / RATE_PRECISION, totalFeeBps)
                * (BPS_DENOM + slippageBps) / BPS_DENOM;

            _pullInbound(effIn, maxIn, nativeIn);

            uint256 dexInSpent = _delegateSwapExactOut(
                impl, effIn, effOut, amountOut, maxIn, address(this), deadline, routeData
            );

            uint256 feeInInput = totalFeeBps == 0 ? 0 : _grossUp(dexInSpent, totalFeeBps) - dexInSpent;
            amountInSpent = dexInSpent + feeInInput;

            uint256 refund = maxIn - amountInSpent;
            if (refund > 0) _refundInbound(effIn, refund, nativeIn);

            if (feeInInput > 0) {
                _distributeInputFee(effIn, feeInInput, affiliateCode, totalFeeBps, deadline, feeSwapData);
            }
        }

        if (nativeOut) {
            WETH.withdraw(amountOut);
            (bool ok, ) = msg.sender.call{value: amountOut}("");
            require(ok, "R15");
        } else {
            IERC20(effOut).safeTransfer(msg.sender, amountOut);
        }

        emit SwapExecuted(dexIdx, _activeImpl(dexIdx), msg.sender, tokenIn, tokenOut, amountInSpent, amountOut);
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Swap with Permit — approve + swap in a single transaction
    // ═════════════════════════════════════════════════════════════════════════

    /// @notice Same as `swapExactIn` but calls EIP-2612 `permit` first,
    ///         allowing token approval and swap in one transaction.
    function swapExactInWithPermit(
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 slippageBps,
        uint256 deadline,
        uint256 dexIdx,
        bytes calldata execData,
        address affiliateCode,
        bytes calldata feeSwapData,
        uint256 permitDeadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external nonReentrant returns (uint256 amountOut) {
        _tryPermit(tokenIn, amountIn, permitDeadline, v, r, s);
        amountOut = _executeSwapExactIn(tokenIn, tokenOut, amountIn, slippageBps, deadline, dexIdx, execData, affiliateCode, feeSwapData);
    }

    /// @notice Same as `swapExactOut` but calls EIP-2612 `permit` first.
    function swapExactOutWithPermit(
        address tokenIn,
        address tokenOut,
        uint256 amountOut,
        uint256 slippageBps,
        uint256 deadline,
        uint256 dexIdx,
        bytes calldata execData,
        address affiliateCode,
        bytes calldata feeSwapData,
        uint256 permitAmount,
        uint256 permitDeadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external nonReentrant returns (uint256 amountInSpent) {
        _tryPermit(tokenIn, permitAmount, permitDeadline, v, r, s);
        amountInSpent = _executeSwapExactOut(tokenIn, tokenOut, amountOut, slippageBps, deadline, dexIdx, execData, affiliateCode, feeSwapData);
    }

    /// @dev Attempt EIP-2612 permit; silently ignore if it fails (the token
    ///      may already be approved, or permit may have been front-run).
    function _tryPermit(address token, uint256 amount, uint256 permitDeadline, uint8 v, bytes32 r, bytes32 s) internal {
        try IERC20Permit(token).permit(msg.sender, address(this), amount, permitDeadline, v, r, s) {} catch {}
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Internal — fee math
    // ═════════════════════════════════════════════════════════════════════════

    /// @dev Resolves total fee bps for a given affiliateCode. Does NOT revert
    ///      for unregistered codes (returns default) — safe for use in quotes.
    function _resolveFeeBps(address affiliateCode) internal view returns (uint16) {
        SwapWizardStorage.Layout storage $ = SwapWizardStorage.layout();
        if ($.treasuryAddress == address(0)) return 0;
        if (affiliateCode == address(0)) return $.treasuryFeeBps;
        SwapWizardStorage.Affiliate storage aff = $.affiliates[affiliateCode];
        if (!aff.exists) return $.treasuryFeeBps;
        return aff.ourFee + aff.theirFee;
    }

    /// @dev Ceil-divides so that `gross - floor(gross*feeBps/BPS) >= net`.
    function _grossUp(uint256 net, uint16 feeBps) internal pure returns (uint256) {
        if (feeBps == 0) return net;
        uint256 denom = BPS_DENOM - feeBps;
        return (net * BPS_DENOM + denom - 1) / denom;
    }

    /// @dev Takes fee from output, splits between treasury and affiliate,
    ///      then delivers net to msg.sender (unwrapping native if needed).
    function _takeFeeAndSplit(
        address effOut,
        uint256 gross,
        bool nativeOut,
        address affiliateCode,
        uint256 deadline,
        bytes memory feeSwapData
    ) internal returns (uint256 netToUser) {
        SwapWizardStorage.Layout storage $ = SwapWizardStorage.layout();

        if ($.treasuryAddress == address(0)) {
            netToUser = gross;
        } else if (affiliateCode == address(0)) {
            uint16 feeBps = $.treasuryFeeBps;
            uint256 fee = feeBps == 0 ? 0 : (gross * feeBps) / BPS_DENOM;
            netToUser = gross - fee;
            if (fee > 0) {
                bool converted = feeSwapData.length > 0
                    && _tryConvertFee(effOut, fee, $.treasuryAddress, deadline, feeSwapData);
                if (!converted) {
                    IERC20(effOut).safeTransfer($.treasuryAddress, fee);
                }
                emit FeeTaken(msg.sender, effOut, fee, feeBps);
            }
        } else {
            SwapWizardStorage.Affiliate storage aff = $.affiliates[affiliateCode];

            if (!aff.exists) {
                emit AffiliateNotFound(affiliateCode);
                uint16 feeBps = $.treasuryFeeBps;
                uint256 fee = feeBps == 0 ? 0 : (gross * feeBps) / BPS_DENOM;
                netToUser = gross - fee;
                if (fee > 0) {
                    bool converted = feeSwapData.length > 0
                        && _tryConvertFee(effOut, fee, $.treasuryAddress, deadline, feeSwapData);
                    if (!converted) {
                        IERC20(effOut).safeTransfer($.treasuryAddress, fee);
                    }
                    emit FeeTaken(msg.sender, effOut, fee, feeBps);
                }
            } else {
                uint16 ourFee = aff.ourFee;
                uint16 theirFee = aff.theirFee;

                if (ourFee == 0 && theirFee == 0) {
                    require(tx.origin == affiliateCode, "R2");
                    netToUser = gross;
                } else {
                    uint256 totalFeeBps = uint256(ourFee) + uint256(theirFee);
                    uint256 totalFee = (gross * totalFeeBps) / BPS_DENOM;
                    netToUser = gross - totalFee;

                    uint256 ourAmount = ourFee == 0 ? 0 : (gross * ourFee) / BPS_DENOM;
                    uint256 theirAmount = totalFee - ourAmount;

                    if (ourAmount > 0) {
                        bool converted = feeSwapData.length > 0
                            && _tryConvertFee(effOut, ourAmount, $.treasuryAddress, deadline, feeSwapData);
                        if (!converted) {
                            IERC20(effOut).safeTransfer($.treasuryAddress, ourAmount);
                        }
                    }
                    if (theirAmount > 0) {
                        IERC20(effOut).safeTransfer(affiliateCode, theirAmount);
                    }
                    emit AffiliateFeeTaken(affiliateCode, effOut, ourAmount, theirAmount, ourFee, theirFee);
                }
            }
        }

        if (nativeOut) {
            WETH.withdraw(netToUser);
            (bool ok, ) = msg.sender.call{value: netToUser}("");
            require(ok, "R15");
        } else {
            IERC20(effOut).safeTransfer(msg.sender, netToUser);
        }
    }

    /// @dev Splits input-side fee (exactOut swaps) between treasury and affiliate.
    function _distributeInputFee(
        address effIn,
        uint256 fee,
        address affiliateCode,
        uint16 totalFeeBps,
        uint256 deadline,
        bytes memory feeSwapData
    ) internal {
        SwapWizardStorage.Layout storage $ = SwapWizardStorage.layout();

        if (affiliateCode == address(0)) {
            bool converted = feeSwapData.length > 0
                && _tryConvertFee(effIn, fee, $.treasuryAddress, deadline, feeSwapData);
            if (!converted) {
                IERC20(effIn).safeTransfer($.treasuryAddress, fee);
            }
            emit FeeTaken(msg.sender, effIn, fee, totalFeeBps);
        } else {
            SwapWizardStorage.Affiliate storage aff = $.affiliates[affiliateCode];

            if (!aff.exists) {
                emit AffiliateNotFound(affiliateCode);
                bool converted = feeSwapData.length > 0
                    && _tryConvertFee(effIn, fee, $.treasuryAddress, deadline, feeSwapData);
                if (!converted) {
                    IERC20(effIn).safeTransfer($.treasuryAddress, fee);
                }
                emit FeeTaken(msg.sender, effIn, fee, totalFeeBps);
            } else {
                uint16 ourFee = aff.ourFee;
                uint16 theirFee = aff.theirFee;

                uint256 ourAmount = ourFee == 0 ? 0 : (fee * ourFee) / totalFeeBps;
                uint256 theirAmount = fee - ourAmount;

                if (ourAmount > 0) {
                    bool converted = feeSwapData.length > 0
                        && _tryConvertFee(effIn, ourAmount, $.treasuryAddress, deadline, feeSwapData);
                    if (!converted) {
                        IERC20(effIn).safeTransfer($.treasuryAddress, ourAmount);
                    }
                }
                if (theirAmount > 0) {
                    IERC20(effIn).safeTransfer(affiliateCode, theirAmount);
                }
                emit AffiliateFeeTaken(affiliateCode, effIn, ourAmount, theirAmount, ourFee, theirFee);
            }
        }
    }

    /// @dev Attempts to swap `fee` of `effOut` into a stablecoin via the
    ///      adapter encoded in `feeSwapData`. Returns `true` on success
    ///      (stablecoin delivered to `treasury_`), `false` on any failure.
    function _tryConvertFee(
        address effOut,
        uint256 fee,
        address treasury_,
        uint256 deadline,
        bytes memory feeSwapData
    ) internal returns (bool) {
        (uint256 feeDexIdx, address feeTokenOut, bytes memory feeExecData) =
            abi.decode(feeSwapData, (uint256, address, bytes));

        SwapWizardStorage.Layout storage $ = SwapWizardStorage.layout();
        if (feeDexIdx >= $.dexes.length || !$.dexes[feeDexIdx].enabled) return false;

        (bool ok, bytes memory ret) = $.dexes[feeDexIdx].impl.delegatecall(
            abi.encodeCall(
                IDexImplementation.swapExactIn,
                (effOut, feeTokenOut, fee, FEE_CONVERSION_SLIPPAGE_BPS, treasury_, deadline, feeExecData)
            )
        );

        if (ok && ret.length >= 32) {
            emit FeeConverted(effOut, feeTokenOut, fee, abi.decode(ret, (uint256)));
        }

        return ok;
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Internal — validation / normalization / native ETH handling
    // ═════════════════════════════════════════════════════════════════════════

    function _validateCommon(
        address tokenIn,
        address tokenOut,
        uint256 amount,
        uint256 slippageBps,
        uint256 deadline
    ) internal view {
        require(block.timestamp <= deadline, "R12");
        require(amount != 0, "R5");
        require(slippageBps <= BPS_DENOM, "R13");
        require(tokenIn != tokenOut, "R6");
    }

    function _effective(address tokenIn, address tokenOut) internal view returns (address effIn, address effOut) {
        effIn = tokenIn == NATIVE ? address(WETH) : tokenIn;
        effOut = tokenOut == NATIVE ? address(WETH) : tokenOut;
    }

    function _normalize(address tokenIn, address tokenOut)
        internal
        view
        returns (address effIn, address effOut, bool nativeIn, bool nativeOut)
    {
        nativeIn = tokenIn == NATIVE;
        nativeOut = tokenOut == NATIVE;
        effIn = nativeIn ? address(WETH) : tokenIn;
        effOut = nativeOut ? address(WETH) : tokenOut;
    }

    function _pullInbound(address token, uint256 amount, bool wrapNative) internal {
        if (wrapNative) {
            require(msg.value == amount, "R11");
            WETH.deposit{value: amount}();
        } else {
            require(msg.value == 0, "R11");
            IERC20(token).safeTransferFrom(msg.sender, address(this), amount);
        }
    }

    function _refundInbound(address token, uint256 amount, bool wasNative) internal {
        if (wasNative) {
            WETH.withdraw(amount);
            (bool ok, ) = msg.sender.call{value: amount}("");
            if (!ok) {
                // Caller is a contract without receive(); refund as WETH.
                WETH.deposit{value: amount}();
                IERC20(address(WETH)).safeTransfer(msg.sender, amount);
            }
        } else {
            IERC20(token).safeTransfer(msg.sender, amount);
        }
    }

    function _activeImpl(uint256 idx) internal view returns (address) {
        SwapWizardStorage.Layout storage $ = SwapWizardStorage.layout();
        require(idx < $.dexes.length, "R7");
        SwapWizardStorage.DexEntry storage d = $.dexes[idx];
        require(d.enabled, "R8");
        return d.impl;
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Internal — delegatecall dispatchers (bubble-up revert semantics)
    // ═════════════════════════════════════════════════════════════════════════

    function _delegateQuoteExactIn(
        address impl,
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        bytes memory execData
    ) internal returns (uint256 amountOut, bytes memory effExec) {
        (bool ok, bytes memory ret) = impl.delegatecall(
            abi.encodeCall(IDexImplementation.quoteExactIn, (tokenIn, tokenOut, amountIn, execData))
        );
        _bubbleOnFail(ok, ret);
        (amountOut, effExec) = abi.decode(ret, (uint256, bytes));
    }

    function _delegateQuoteExactOut(
        address impl,
        address tokenIn,
        address tokenOut,
        uint256 amountOut,
        bytes memory execData
    ) internal returns (uint256 amountIn, bytes memory effExec) {
        (bool ok, bytes memory ret) = impl.delegatecall(
            abi.encodeCall(IDexImplementation.quoteExactOut, (tokenIn, tokenOut, amountOut, execData))
        );
        _bubbleOnFail(ok, ret);
        (amountIn, effExec) = abi.decode(ret, (uint256, bytes));
    }

    function _delegateSwapExactIn(
        address impl,
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 minOut,
        address recipient,
        uint256 deadline,
        bytes memory execData
    ) internal returns (uint256 amountOut) {
        (bool ok, bytes memory ret) = impl.delegatecall(
            abi.encodeCall(
                IDexImplementation.swapExactIn,
                (tokenIn, tokenOut, amountIn, minOut, recipient, deadline, execData)
            )
        );
        _bubbleOnFail(ok, ret);
        amountOut = abi.decode(ret, (uint256));
    }

    function _delegateSwapExactOut(
        address impl,
        address tokenIn,
        address tokenOut,
        uint256 amountOut,
        uint256 maxIn,
        address recipient,
        uint256 deadline,
        bytes memory execData
    ) internal returns (uint256 amountInSpent) {
        (bool ok, bytes memory ret) = impl.delegatecall(
            abi.encodeCall(
                IDexImplementation.swapExactOut,
                (tokenIn, tokenOut, amountOut, maxIn, recipient, deadline, execData)
            )
        );
        _bubbleOnFail(ok, ret);
        amountInSpent = abi.decode(ret, (uint256));
    }

    /// @dev Forwards the raw revert reason from a failed delegatecall.
    function _bubbleOnFail(bool ok, bytes memory ret) private pure {
        if (ok) return;
        if (ret.length == 0) revert("R14");
        assembly ("memory-safe") {
            revert(add(ret, 32), mload(ret))
        }
    }

    // ═════════════════════════════════════════════════════════════════════════
    //  Receive — only accept ETH from the WETH contract on unwrap
    // ═════════════════════════════════════════════════════════════════════════

    receive() external payable {}
}



// ============================================================
// FILE: src/interfaces/IWETH.sol
// ============================================================
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

interface IWETH {
    function deposit() external payable;
    function withdraw(uint256 amount) external;
    function balanceOf(address) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
}



// ============================================================
// FILE: src/libraries/LiquidityRouterStorage.sol
// ============================================================
// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.28;

/// @title  LiquidityRouterStorage
/// @notice ERC-7201 namespaced storage shared by SwapWizardLiquidityRouter
///         and every ILiquidityImplementation that runs inside the Router
///         via `delegatecall`.
/// @dev    Slot was computed as:
///             keccak256(abi.encode(uint256(keccak256("swapwizard.liquidity.v1")) - 1))
///               & ~bytes32(uint256(0xff))
library LiquidityRouterStorage {
    /// @custom:storage-location erc7201:swapwizard.liquidity.v1
    struct Layout {
        /// @notice The append-only liquidity adapter registry. Index is
        ///         stable and is the public identifier of each adapter
        ///         (the `adapterIdx` argument used by Router entry points).
        LiquidityAdapterEntry[] adapters;

        /// @notice Lazy-approval cache. `true` means `token` is already
        ///         approved to `spender` for `type(uint256).max`.
        ///         Written by adapters the first time they interact with
        ///         a new position manager / pool contract.
        mapping(address spender => mapping(address token => bool approved)) approved;
    }

    /// @notice A single row of the adapter registry.
    struct LiquidityAdapterEntry {
        address impl;
        bytes32 kind;
        string  name;
        bool    enabled;
    }

    bytes32 internal constant SLOT =
        0x0e5e056712b7492e0afad84780a6dfc06ddbe21bd5f3c27d5d017df7c731e600;

    function layout() internal pure returns (Layout storage $) {
        assembly {
            $.slot := SLOT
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
// FILE: lib/openzeppelin-contracts/contracts/access/IAccessControl.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.4.0) (access/IAccessControl.sol)

pragma solidity >=0.8.4;

/**
 * @dev External interface of AccessControl declared to support ERC-165 detection.
 */
interface IAccessControl {
    /**
     * @dev The `account` is missing a role.
     */
    error AccessControlUnauthorizedAccount(address account, bytes32 neededRole);

    /**
     * @dev The caller of a function is not the expected one.
     *
     * NOTE: Don't confuse with {AccessControlUnauthorizedAccount}.
     */
    error AccessControlBadConfirmation();

    /**
     * @dev Emitted when `newAdminRole` is set as ``role``'s admin role, replacing `previousAdminRole`
     *
     * `DEFAULT_ADMIN_ROLE` is the starting admin for all roles, despite
     * {RoleAdminChanged} not being emitted to signal this.
     */
    event RoleAdminChanged(bytes32 indexed role, bytes32 indexed previousAdminRole, bytes32 indexed newAdminRole);

    /**
     * @dev Emitted when `account` is granted `role`.
     *
     * `sender` is the account that originated the contract call. This account bears the admin role (for the granted role).
     * Expected in cases where the role was granted using the internal {AccessControl-_grantRole}.
     */
    event RoleGranted(bytes32 indexed role, address indexed account, address indexed sender);

    /**
     * @dev Emitted when `account` is revoked `role`.
     *
     * `sender` is the account that originated the contract call:
     *   - if using `revokeRole`, it is the admin role bearer
     *   - if using `renounceRole`, it is the role bearer (i.e. `account`)
     */
    event RoleRevoked(bytes32 indexed role, address indexed account, address indexed sender);

    /**
     * @dev Returns `true` if `account` has been granted `role`.
     */
    function hasRole(bytes32 role, address account) external view returns (bool);

    /**
     * @dev Returns the admin role that controls `role`. See {grantRole} and
     * {revokeRole}.
     *
     * To change a role's admin, use {AccessControl-_setRoleAdmin}.
     */
    function getRoleAdmin(bytes32 role) external view returns (bytes32);

    /**
     * @dev Grants `role` to `account`.
     *
     * If `account` had not been already granted `role`, emits a {RoleGranted}
     * event.
     *
     * Requirements:
     *
     * - the caller must have ``role``'s admin role.
     */
    function grantRole(bytes32 role, address account) external;

    /**
     * @dev Revokes `role` from `account`.
     *
     * If `account` had been granted `role`, emits a {RoleRevoked} event.
     *
     * Requirements:
     *
     * - the caller must have ``role``'s admin role.
     */
    function revokeRole(bytes32 role, address account) external;

    /**
     * @dev Revokes `role` from the calling account.
     *
     * Roles are often managed via {grantRole} and {revokeRole}: this function's
     * purpose is to provide a mechanism for accounts to lose their privileges
     * if they are compromised (such as when a trusted device is misplaced).
     *
     * If the calling account had been granted `role`, emits a {RoleRevoked}
     * event.
     *
     * Requirements:
     *
     * - the caller must be `callerConfirmation`.
     */
    function renounceRole(bytes32 role, address callerConfirmation) external;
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
// FILE: lib/openzeppelin-contracts/contracts/utils/introspection/ERC165.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.4.0) (utils/introspection/ERC165.sol)

pragma solidity ^0.8.20;

import {IERC165} from "./IERC165.sol";

/**
 * @dev Implementation of the {IERC165} interface.
 *
 * Contracts that want to implement ERC-165 should inherit from this contract and override {supportsInterface} to check
 * for the additional interface id that will be supported. For example:
 *
 * ```solidity
 * function supportsInterface(bytes4 interfaceId) public view virtual override returns (bool) {
 *     return interfaceId == type(MyInterface).interfaceId || super.supportsInterface(interfaceId);
 * }
 * ```
 */
abstract contract ERC165 is IERC165 {
    /// @inheritdoc IERC165
    function supportsInterface(bytes4 interfaceId) public view virtual returns (bool) {
        return interfaceId == type(IERC165).interfaceId;
    }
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
// FILE: src/interfaces/IDexImplementation.sol
// ============================================================
// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.28;

/// @title  IDexImplementation
/// @notice Interface every DEX adapter must satisfy to be registered in
///         SwapWizardCore. Adapters are invoked by the Core via `delegatecall`,
///         so they MUST keep their own storage empty: all state visible at
///         runtime is the Core's (see SwapWizardStorage).
///
/// @dev    The `execData` blob is opaque to the Core. Adapters decide their
///         own encoding — typically the pool discriminators they need (fee
///         tier for V3 forks, tickSpacing for Slipstream, PoolKey for V4,
///         SplitLeg[] for SplitRouter, etc).
///
///         Two execution modes are supported:
///           * Off-chain pre-picked. Off-chain calls `quoteExactIn` on every
///             registered DEX in parallel (staticcall), compares, and then
///             invokes `swapExactIn` on the winner passing back the exact
///             `execData` returned by the quote. This skips a second pool
///             discovery on-chain.
///           * On-chain discovery. `swapExactIn` is called with an empty
///             `execData`; the adapter is expected to rediscover the best
///             pool itself.
interface IDexImplementation {
    /// @notice Stable tag identifying the adapter family. Examples:
    ///         "UNIV3_SR02", "UNIV3_LEGACY", "SLIPSTREAM", "UNIV4", "SPLIT".
    /// @dev    Returned from a pure function so the off-chain picker can read
    ///         it without a state call. Each concrete adapter hardcodes its
    ///         own value.
    function kind() external pure returns (bytes32);

    /// @notice Best-effort liquidity indicator for the (tokenIn, tokenOut)
    ///         pair across the pools this adapter can route through. The
    ///         unit is adapter-specific (for V3-style it's `liquidity()` —
    ///         virtual L, not reserves); only meaningful for intra-family
    ///         ranking, not cross-family comparison.
    /// @return liquidity 0 if no routable pool exists.
    function liquidityFor(address tokenIn, address tokenOut) external view returns (uint256 liquidity);

    /// @notice Simulate an exact-input swap and return the predicted output
    ///         along with the `execData` blob required to replay the same
    ///         route in `swapExactIn`.
    /// @dev    Not `view`: Uniswap V3-style quoters work by simulating a
    ///         swap in a try/revert pattern, which mutates transient state
    ///         during the call even if it reverts back. Off-chain callers
    ///         should invoke via `eth_call` (staticcall) to avoid any actual
    ///         state change.
    ///
    ///         `execDataIn` controls behavior:
    ///           * Empty → discover the best route on-chain, return it in
    ///             `execDataOut`. Used by the off-chain picker's initial
    ///             parallel staticcall.
    ///           * Non-empty → quote the exact route encoded in this blob.
    ///             Used by the Core to produce the slippage guard for a
    ///             pre-picked swap without re-running discovery. `execDataOut`
    ///             is returned unchanged (or normalized if needed).
    /// @return amountOut  Predicted output if the route were executed now.
    /// @return execDataOut Canonical blob to pass back to `swapExactIn`.
    ///                     Empty if no route was found.
    function quoteExactIn(address tokenIn, address tokenOut, uint256 amountIn, bytes calldata execDataIn)
        external
        returns (uint256 amountOut, bytes memory execDataOut);

    /// @notice Simulate an exact-output swap: how much `tokenIn` is needed
    ///         to receive exactly `amountOut` of `tokenOut`.
    ///         `execDataIn` follows the same empty/non-empty semantics as in
    ///         `quoteExactIn`.
    /// @return amountIn   Predicted input required.
    /// @return execDataOut Canonical blob to pass back to `swapExactOut`.
    function quoteExactOut(address tokenIn, address tokenOut, uint256 amountOut, bytes calldata execDataIn)
        external
        returns (uint256 amountIn, bytes memory execDataOut);

    /// @notice Execute an exact-input swap.
    /// @dev    Invoked by the Core via `delegatecall`. `tokenIn` balance is
    ///         assumed to already sit in `address(this)` (the Core); the
    ///         adapter is responsible for approving the target router if
    ///         needed (using the shared approval cache in SwapWizardStorage)
    ///         and delivering `tokenOut` directly to `recipient`.
    ///
    ///         If `execData` is empty, the adapter rediscovers the best
    ///         route on-chain. Otherwise it executes the exact route encoded
    ///         in `execData` (used by `swapExactIn` after an off-chain quote).
    ///
    ///         MUST revert on routing failure (returns-0 is not a success).
    /// @param  minOut    Slippage guard. The adapter MUST revert if the
    ///                   actual output is below this value.
    /// @param  deadline  Timestamp after which the swap must revert.
    /// @return amountOut Actual `tokenOut` delivered to `recipient`.
    function swapExactIn(
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 minOut,
        address recipient,
        uint256 deadline,
        bytes calldata execData
    ) external payable returns (uint256 amountOut);

    /// @notice Execute an exact-output swap.
    /// @dev    Pulls at most `maxIn` from `address(this)`'s `tokenIn` balance
    ///         and delivers exactly `amountOut` of `tokenOut` to `recipient`.
    ///         Any unspent `tokenIn` remains in `address(this)` — the Core
    ///         is responsible for refunding the user.
    /// @return amountInSpent Actual `tokenIn` consumed (≤ maxIn).
    function swapExactOut(
        address tokenIn,
        address tokenOut,
        uint256 amountOut,
        uint256 maxIn,
        address recipient,
        uint256 deadline,
        bytes calldata execData
    ) external payable returns (uint256 amountInSpent);
}



// ============================================================
// FILE: src/libraries/SwapWizardStorage.sol
// ============================================================
// SPDX-License-Identifier: BUSL-1.1
pragma solidity ^0.8.28;

/// @title  SwapWizardStorage
/// @notice ERC-7201 namespaced storage shared by SwapWizardCore and every
///         IDexImplementation that runs inside the Core via `delegatecall`.
///         Using a namespaced slot keeps our state out of the 0/1 slots used
///         by OpenZeppelin's AccessControl / ReentrancyGuard, and makes slot
///         collisions between Core and impls structurally impossible.
/// @dev    Slot was computed as:
///             keccak256(abi.encode(uint256(keccak256("swapwizard.core.v1")) - 1)) & ~bytes32(uint256(0xff))
library SwapWizardStorage {
    /// @custom:storage-location erc7201:swapwizard.core.v1
    struct Layout {
        /// @notice The append-only DEX registry. Index is stable and is the
        ///         public identifier of each DEX (the `dexIdx` argument used
        ///         by every Core entry point and by SplitRouter legs).
        DexEntry[] dexes;
        /// @notice Lazy-approval cache. `true` means `token` is already
        ///         approved to `spender` for `type(uint256).max`.
        ///         Written by impls the first time they hit a new router.
        mapping(address spender => mapping(address token => bool approved)) approved;

        /// @notice Recipient of the protocol fee. If `address(0)`, no fee is
        ///         ever taken regardless of `treasuryFeeBps` or affiliate entries.
        address treasuryAddress;
        /// @notice Default fee in bps (1/10_000) applied to every swap when
        ///         no affiliate code is provided. Initialized to 5 (0.05 %)
        ///         by the Core constructor. Structural bound:
        ///         `< BPS_DENOM` — anything ≥ 100 % is degenerate.
        uint16 treasuryFeeBps;
        /// @notice Registered affiliates with configurable fee split.
        mapping(address => Affiliate) affiliates;
        /// @notice Enumerable list of affiliate addresses for off-chain queries.
        address[] affiliateList;
    }

    /// @notice A single row of the registry.
    ///         `impl`    — address of an IDexImplementation deployed on this chain.
    ///         `kind`    — opaque tag (e.g. "UNIV3_SR02", "UNIV3_LEGACY",
    ///                     "SLIPSTREAM", "SPLIT") that tells the off-chain
    ///                     picker how to encode the `execData` blob.
    ///         `name`    — human-readable label (e.g. "Uniswap V3", "Aerodrome Slipstream").
    ///         `enabled` — EMERGENCY_ROLE can flip this to pause a DEX without
    ///                     shifting indexes.
    struct DexEntry {
        address impl;
        bytes32 kind;
        string name;
        bool enabled;
    }

    /// @notice Affiliate configuration.
    ///         `ourFee`   — bps retained by protocol treasury.
    ///         `theirFee` — bps sent to the affiliate address.
    ///         `exists`   — distinguishes "not registered" from "registered with (0,0)".
    ///         Packed into a single slot (5 bytes).
    struct Affiliate {
        uint16 ourFee;
        uint16 theirFee;
        bool   exists;
    }

    bytes32 internal constant SLOT = 0x97544f499d3937c3024f1475d21de7067452902ac9a3252197cf6a1199a83800;

    function layout() internal pure returns (Layout storage $) {
        assembly ("memory-safe") {
            $.slot := SLOT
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

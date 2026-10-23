// SPDX-License-Identifier: UNLICENSED
// Flattened source downloaded from Etherscan
// Address: 0x01234ba22cbbedea9700dcb96c598c9b46d72d40
// Contract Name: ROY_ST_savUSD_V2_ExecutorModule



// ============================================================
// FILE: src/modules/ROY_ST_savUSD_V2_ExecutorModule.sol
// ============================================================
/// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

import { ISafe } from "../../lib/safe-smart-account/contracts/interfaces/ISafe.sol";
import { IRoycoVaultTrancheV2 } from "../interfaces/tranche/IRoycoVaultTrancheV2.sol";
import { IZodiacRoles } from "../interfaces/zodiac/IZodiacRoles.sol";
import { ROY_ST_savUSD_ExecutorModule } from "./ROY_ST_savUSD_ExecutorModule.sol";

/// @title ROY_ST_savUSD_V2_ExecutorModule
/// @notice savUSD executor module for V2 (v1.1.1) senior tranches — overrides deposit/redeem encoding only
contract ROY_ST_savUSD_V2_ExecutorModule is ROY_ST_savUSD_ExecutorModule {
    constructor(
        ISafe _executorMultisig,
        ISafe _curationMultisig,
        IZodiacRoles _curationMultisigRolesModule,
        address _seniorTranche,
        bytes32 _savUSDRoleKey,
        bytes32 _dawnMarketsRoleKey
    )
        ROY_ST_savUSD_ExecutorModule(
            _executorMultisig,
            _curationMultisig,
            _curationMultisigRolesModule,
            _seniorTranche,
            _savUSDRoleKey,
            _dawnMarketsRoleKey
        )
    { }

    /// @notice V2 deposit: deposit(uint256 assets, address receiver) — no controller param
    function _encodeSeniorTrancheDeposit(uint256 _amount) internal view override returns (bytes memory) {
        return abi.encodeCall(IRoycoVaultTrancheV2.deposit, (_amount, address(CURATION_MULTISIG)));
    }

    /// @notice V2 redeem: redeem(uint256 shares, address receiver, address owner)
    function _encodeSeniorTrancheRedeem(uint256 _shares) internal view override returns (bytes memory) {
        return abi.encodeCall(
            IRoycoVaultTrancheV2.redeem, (_shares, address(CURATION_MULTISIG), address(CURATION_MULTISIG))
        );
    }
}



// ============================================================
// FILE: lib/safe-smart-account/contracts/interfaces/ISafe.sol
// ============================================================
// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity >=0.7.0 <0.9.0;

import {Enum} from "./../libraries/Enum.sol";
import {IFallbackManager} from "./IFallbackManager.sol";
import {IGuardManager} from "./IGuardManager.sol";
import {IModuleManager} from "./IModuleManager.sol";
import {INativeCurrencyPaymentFallback} from "./INativeCurrencyPaymentFallback.sol";
import {IOwnerManager} from "./IOwnerManager.sol";
import {IStorageAccessible} from "./IStorageAccessible.sol";

/**
 * @title ISafe - A multisignature wallet interface with support for confirmations using signed messages based on EIP-712.
 * @author @safe-global/safe-protocol
 */
interface ISafe is INativeCurrencyPaymentFallback, IModuleManager, IGuardManager, IOwnerManager, IFallbackManager, IStorageAccessible {
    event SafeSetup(address indexed initiator, address[] owners, uint256 threshold, address initializer, address fallbackHandler);
    event ApproveHash(bytes32 indexed approvedHash, address indexed owner);
    event SignMsg(bytes32 indexed msgHash);
    event ExecutionFailure(bytes32 indexed txHash, uint256 payment);
    event ExecutionSuccess(bytes32 indexed txHash, uint256 payment);

    /**
     * @notice Sets an initial storage of the Safe contract.
     * @dev This method can only be called once.
     *      If a proxy was created without setting up, anyone can call setup and claim the proxy.
     *      This method emits a {SafeSetup} event with the setup parameters instead of reading from storage,
     *      which may be inaccurate if the delegate call to `to` modifies the owners, threshold or fallback handler.
     * @param _owners List of Safe owners.
     * @param _threshold Number of required confirmations for a Safe transaction.
     * @param to Contract address for optional delegate call.
     * @param data Data payload for optional delegate call.
     * @param fallbackHandler Handler for fallback calls to this contract
     * @param paymentToken Token that should be used for the payment (0 is ETH)
     * @param payment Value that should be paid
     * @param paymentReceiver Address that should receive the payment (or 0 if tx.origin)
     */
    function setup(
        address[] calldata _owners,
        uint256 _threshold,
        address to,
        bytes calldata data,
        address fallbackHandler,
        address paymentToken,
        uint256 payment,
        address payable paymentReceiver
    ) external;

    /** @notice Executes a `operation` {0: Call, 1: DelegateCall} transaction to `to` with `value` (Native Currency)
     *          and pays `gasPrice` * `gasLimit` in `gasToken` token to `refundReceiver`.
     * @dev The fees are always transferred, even if the user transaction fails.
     *      This method doesn't perform any sanity check of the transaction, such as:
     *      - if the contract at `to` address has code or not
     *      - if the `gasToken` is a contract or not
     *      It is the responsibility of the caller to perform such checks.
     * @param to Destination address of Safe transaction.
     * @param value Ether value of Safe transaction.
     * @param data Data payload of Safe transaction.
     * @param operation Operation type of Safe transaction.
     * @param safeTxGas Gas that should be used for the Safe transaction.
     * @param baseGas Gas costs that are independent of the transaction execution(e.g. base transaction fee, signature check, payment of the refund)
     * @param gasPrice Gas price that should be used for the payment calculation.
     * @param gasToken Token address (or 0 if ETH) that is used for the payment.
     * @param refundReceiver Address of receiver of gas payment (or 0 if tx.origin).
     * @param signatures Signature data that should be verified.
     *                   Can be packed ECDSA signature ({bytes32 r}{bytes32 s}{uint8 v}), contract signature (EIP-1271) or approved hash.
     * @return success Boolean indicating transaction's success.
     */
    function execTransaction(
        address to,
        uint256 value,
        bytes calldata data,
        Enum.Operation operation,
        uint256 safeTxGas,
        uint256 baseGas,
        uint256 gasPrice,
        address gasToken,
        address payable refundReceiver,
        bytes memory signatures
    ) external payable returns (bool success);

    /**
     * @notice Checks whether the signature provided is valid for the provided data and hash and executor. Reverts otherwise.
     * @param executor Address that executes the transaction.
     *        ⚠️⚠️⚠️ Make sure that the executor address is a legitimate executor.
     *        Incorrectly passed the executor might reduce the threshold by 1 signature. ⚠️⚠️⚠️
     * @param dataHash Hash of the data (could be either a message hash or transaction hash)
     * @param signatures Signature data that should be verified.
     *                   Can be packed ECDSA signature ({bytes32 r}{bytes32 s}{uint8 v}), contract signature (EIP-1271) or approved hash.
     */
    function checkSignatures(address executor, bytes32 dataHash, bytes memory signatures) external view;

    /**
     * @notice Checks whether the signature provided is valid for the provided data and hash. Reverts otherwise.
     * @dev Since the EIP-1271 does an external call, be mindful of reentrancy attacks.
     * @param executor Address that executes the transaction.
     *        ⚠️⚠️⚠️ Make sure that the executor address is a legitimate executor.
     *        Incorrectly passed the executor might reduce the threshold by 1 signature. ⚠️⚠️⚠️
     * @param dataHash Hash of the data (could be either a message hash or transaction hash)
     * @param signatures Signature data that should be verified.
     *                   Can be packed ECDSA signature ({bytes32 r}{bytes32 s}{uint8 v}), contract signature (EIP-1271) or approved hash.
     * @param requiredSignatures Amount of required valid signatures.
     */
    function checkNSignatures(address executor, bytes32 dataHash, bytes memory signatures, uint256 requiredSignatures) external view;

    /**
     * @notice Marks hash `hashToApprove` as approved.
     * @dev This can be used with a pre-approved hash transaction signature.
     *      IMPORTANT: The approved hash stays approved forever. There's no revocation mechanism, so it behaves similarly to ECDSA signatures
     * @param hashToApprove The hash to mark as approved for signatures that are verified by this contract.
     */
    function approveHash(bytes32 hashToApprove) external;

    /**
     * @dev Returns the domain separator for this contract, as defined in the EIP-712 standard.
     * @return bytes32 The domain separator hash.
     */
    function domainSeparator() external view returns (bytes32);

    /**
     * @notice Returns transaction hash to be signed by owners.
     * @param to Destination address.
     * @param value Ether value.
     * @param data Data payload.
     * @param operation Operation type.
     * @param safeTxGas Gas that should be used for the safe transaction.
     * @param baseGas Gas costs for data used to trigger the safe transaction.
     * @param gasPrice Maximum gas price that should be used for this transaction.
     * @param gasToken Token address (or 0 if ETH) that is used for the payment.
     * @param refundReceiver Address of receiver of gas payment (or 0 if tx.origin).
     * @param _nonce Transaction nonce.
     * @return Transaction hash.
     */
    function getTransactionHash(
        address to,
        uint256 value,
        bytes calldata data,
        Enum.Operation operation,
        uint256 safeTxGas,
        uint256 baseGas,
        uint256 gasPrice,
        address gasToken,
        address refundReceiver,
        uint256 _nonce
    ) external view returns (bytes32);

    /**
     * External getter function for state variables.
     */

    /**
     * @notice Returns the version of the Safe contract.
     * @return Version string.
     */
    // solhint-disable-next-line
    function VERSION() external view returns (string memory);

    /**
     * @notice Returns the nonce of the Safe contract.
     * @return Nonce.
     */
    function nonce() external view returns (uint256);

    /**
     * @notice Returns a uint if the messageHash is signed by the owner.
     * @param messageHash Hash of message that should be checked.
     * @return Number denoting if an owner signed the hash.
     */
    function signedMessages(bytes32 messageHash) external view returns (uint256);

    /**
     * @notice Returns a uint if the messageHash is approved by the owner.
     * @param owner Owner address that should be checked.
     * @param messageHash Hash of message that should be checked.
     * @return Number denoting if an owner approved the hash.
     */
    function approvedHashes(address owner, bytes32 messageHash) external view returns (uint256);
}



// ============================================================
// FILE: src/interfaces/tranche/IRoycoVaultTrancheV2.sol
// ============================================================
// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

import { TrancheType } from "../../libraries/Types.sol";
import { AssetClaims } from "../../libraries/Types.sol";
import { IRoycoVaultTrancheCommon } from "./IRoycoVaultTrancheCommon.sol";

/// @title IRoycoVaultTrancheV2
/// @notice Minimal interface for Royco Dawn V2 (v1.1.1) Senior Tranches used by executor modules
/// @dev Key differences from V1: deposit takes 2 params (no controller), redeem returns uint256 (not AssetClaims)
interface IRoycoVaultTrancheV2 is IRoycoVaultTrancheCommon {
    /// @notice Deposits assets into the tranche
    /// @param _assets The amount of assets to deposit
    /// @param _receiver The address to receive the minted shares
    /// @return shares The number of shares minted
    function deposit(uint256 _assets, address _receiver) external returns (uint256 shares);

    /// @notice Redeems shares from the tranche
    /// @param _shares The number of shares to redeem
    /// @param _receiver The address to receive the redeemed assets
    /// @param _owner The owner of the shares
    /// @return claims The breakdown of assets redeemed
    function redeem(uint256 _shares, address _receiver, address _owner) external returns (AssetClaims memory claims);
}



// ============================================================
// FILE: src/interfaces/zodiac/IZodiacRoles.sol
// ============================================================
// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

import { Enum } from "../../../lib/safe-smart-account/contracts/libraries/Enum.sol";

interface IZodiacRoles {
    /// @dev Passes a transaction to the modifier assuming the specified role. Expects return data.
    /// @param to Destination address of module transaction
    /// @param value Ether value of module transaction
    /// @param data Data payload of module transaction
    /// @param operation Operation type of module transaction
    /// @param roleKey Identifier of the role to assume for this transaction
    /// @param shouldRevert Should the function revert on inner execution returning success false?
    /// @notice Can only be called by enabled modules
    function execTransactionWithRoleReturnData(
        address to,
        uint256 value,
        bytes calldata data,
        Enum.Operation operation,
        bytes32 roleKey,
        bool shouldRevert
    )
        external
        returns (bool success, bytes memory returnData);
}



// ============================================================
// FILE: src/modules/ROY_ST_savUSD_ExecutorModule.sol
// ============================================================
/// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

import { IERC1271 } from "../../lib/openzeppelin-contracts/contracts/interfaces/IERC1271.sol";
import { IERC20 } from "../../lib/openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";
import { IERC20Metadata } from "../../lib/openzeppelin-contracts/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import { SafeERC20 } from "../../lib/openzeppelin-contracts/contracts/token/ERC20/utils/SafeERC20.sol";
import { ISafe } from "../../lib/safe-smart-account/contracts/interfaces/ISafe.sol";
import { WAD } from "../Constants.sol";
import { IAvantMinting } from "../interfaces/avant/IAvantMinting.sol";
import { IStakedAvant } from "../interfaces/avant/IStakedAvant.sol";
import { IRoycoVaultTranche } from "../interfaces/tranche/IRoycoVaultTranche.sol";
import { IZodiacRoles } from "../interfaces/zodiac/IZodiacRoles.sol";
import { toTrancheUnits } from "../libraries/Units.sol";
import { BaseSeniorTrancheExecutionModule } from "./base/BaseSeniorTrancheExecutionModule.sol";

/// @title ROY_ST_savUSD_ExecutorModule
/// @notice A module for executing transactions on the Avant protocol
contract ROY_ST_savUSD_ExecutorModule is BaseSeniorTrancheExecutionModule, IERC1271 {
    using SafeERC20 for IERC20;

    IERC20 public constant AVUSD = IERC20(0x24dE8771bC5DdB3362Db529Fc3358F2df3A0E346);
    IStakedAvant public constant SAVUSD = IStakedAvant(0x06d47F3fb376649c3A9Dafe069B3D6E35572219E);
    IAvantMinting public constant AVANT_MINTING = IAvantMinting(0xcb43139E90f019624e3B76C56FB05394B162A49c);
    bytes32 public immutable SAVUSD_ROLE_KEY;
    bytes32 public immutable DAWN_MARKETS_ROLE_KEY;

    /// @notice EIP 1271 magic value hash
    bytes4 private constant EIP1271_MAGICVALUE = bytes4(keccak256("isValidSignature(bytes32,bytes)"));
    uint256 private immutable USDC_PRECISION;
    uint256 private immutable AVUSD_PRECISION;

    /// @notice Mapping of whitelisted avant orders
    mapping(bytes32 orderHash => bool) public isAvantOrderQueued;
    uint256 public avUSDToUSDCConversionRateWAD;

    /// @notice Thrown when there is no avUSD to deposit
    error NoAVUSDToDeposit();

    /// @notice Thrown when there are no ST shares to redeem
    error NoSTSharesToRedeem();

    /// @notice Thrown when the senior tranche asset is not savUSD
    error SeniorTrancheAssetNotSAVUSD();

    /// @notice Thrown when the collateral amount and avantcoin amount are not equivalent
    error CollateralAmountAndAvantcoinAmountNotEquivalent();

    /// @notice Thrown when the expiry is in the past
    error InvalidExpiry();

    /// @notice Thrown when the benefactor is not this module
    error InvalidBenefactor();

    /// @notice Thrown when the collateral asset is not USDC
    error InvalidCollateralAsset();

    /// @notice Thrown when the collateral amount is 0
    error InvalidCollateralAmount();

    /// @notice Thrown when the avantcoin amount is 0
    error InvalidAvantcoinAmount();

    /// @notice Thrown when the order type is invalid
    error InvalidOrderType();

    /// @notice Thrown when the avant order is not queued
    error AvantOrderNotQueued(bytes32 orderHash);

    /// @notice Thrown when the beneficiary is not the curation multisig
    error InvalidBeneficiary();

    /// @notice Thrown when the avant order is already queued
    error AvantOrderAlreadyQueued(bytes32 orderHash);

    /// @notice Event emitted when an avant order is queued
    event AvantOrderQueued(IAvantMinting.Order order, bytes32 indexed orderHash);

    /// @notice Event emitted when an avant order is deleted
    event AvantOrderDeleted(IAvantMinting.Order order, bytes32 indexed orderHash);

    /// @notice Event emitted when the avUSD to USDC conversion rate is set
    event AvUSDToUSDCConversionRateWADSet(uint256 avUSDToUSDCConversionRateWAD);

    /// @notice Event emitted when an avant order is cleaned up
    event AvantOrderCleanedUp(IAvantMinting.Order order, bytes32 indexed orderHash);

    constructor(
        ISafe _executorMultisig,
        ISafe _curationMultisig,
        IZodiacRoles _curationMultisigRolesModule,
        address _seniorTranche,
        bytes32 _savUSDRoleKey,
        bytes32 _dawnMarketsRoleKey
    )
        BaseSeniorTrancheExecutionModule(
            _executorMultisig, _curationMultisig, _curationMultisigRolesModule, _seniorTranche, 43_114
        )
    {
        require(_seniorTrancheAsset() == address(SAVUSD), SeniorTrancheAssetNotSAVUSD());

        SAVUSD_ROLE_KEY = _savUSDRoleKey;
        DAWN_MARKETS_ROLE_KEY = _dawnMarketsRoleKey;
        USDC_PRECISION = 10 ** uint256(IERC20Metadata(address(USDC)).decimals());
        AVUSD_PRECISION = 10 ** uint256(IERC20Metadata(address(AVUSD)).decimals());
        // Set the initial avUSD to USDC conversion rate to 1:1
        avUSDToUSDCConversionRateWAD = WAD;
    }

    /// @notice Queues an avant order for execution
    /// @param _order The avant order to queue
    function queueAvantOrder(IAvantMinting.Order calldata _order) external onlyExecutorMultisig {
        bytes32 avantOrderHash = AVANT_MINTING.hashOrder(_order);
        require(!isAvantOrderQueued[avantOrderHash], AvantOrderAlreadyQueued(avantOrderHash));

        // Validate the order
        _validateAvantOrder(_order);

        // If the order is a mint, transfer collateral from the CURATOR_MULTISIG to this contract
        // and approve the AvantMinting contract to spend the collateral
        if (_order.order_type == IAvantMinting.OrderType.MINT) {
            // Transfer collateral from the CURATOR_MULTISIG to this contract
            _callFromCurationMultisig(
                address(USDC),
                0,
                abi.encodeCall(IERC20.transfer, (address(this), _order.collateral_amount)),
                SAVUSD_ROLE_KEY
            );

            // Approve the AvantMinting contract to spend the collateral
            USDC.safeIncreaseAllowance(address(AVANT_MINTING), _order.collateral_amount);
        } else if (_order.order_type == IAvantMinting.OrderType.REDEEM) {
            // Transfer avUSD from the CURATOR_MULTISIG to this contract
            _callFromCurationMultisig(
                address(AVUSD),
                0,
                abi.encodeCall(IERC20.transfer, (address(this), _order.avantcoin_amount)),
                SAVUSD_ROLE_KEY
            );

            // Approve the AvantMinting contract to burn the avUSD
            AVUSD.safeIncreaseAllowance(address(AVANT_MINTING), _order.avantcoin_amount);
        } else {
            revert InvalidOrderType();
        }

        // Whitelist the order
        isAvantOrderQueued[avantOrderHash] = true;
        emit AvantOrderQueued(_order, avantOrderHash);
    }

    /// @notice Cleans up an avant order from the whitelist
    /// @param _order The avant order to cleanup
    function cleanupAvantOrder(IAvantMinting.Order calldata _order) external onlyExecutorMultisig {
        bytes32 avantOrderHash = AVANT_MINTING.hashOrder(_order);
        require(isAvantOrderQueued[avantOrderHash], AvantOrderNotQueued(avantOrderHash));

        // Unwhitelist the order
        delete isAvantOrderQueued[avantOrderHash];
        emit AvantOrderDeleted(_order, avantOrderHash);

        // Check if the order was processed, this can be done by verifying the nonce
        try AVANT_MINTING.verifyNonce(address(this), _order.nonce) { }
        catch {
            // Order was processed, do not execute the cleanup
            return;
        }

        // If the order was not processed, execute the cleanup
        if (_order.order_type == IAvantMinting.OrderType.MINT) {
            // Undo any approvals
            USDC.safeDecreaseAllowance(address(AVANT_MINTING), _order.collateral_amount);
            // Transfer collateral from this contract to the curation multisig
            USDC.safeTransfer(address(CURATION_MULTISIG), _order.collateral_amount);
        } else if (_order.order_type == IAvantMinting.OrderType.REDEEM) {
            // Transfer avUSD from this contract to the curation multisig
            AVUSD.safeDecreaseAllowance(address(AVANT_MINTING), _order.avantcoin_amount);
            // Transfer avUSD from this contract to the curation multisig
            AVUSD.safeTransfer(address(CURATION_MULTISIG), _order.avantcoin_amount);
        }

        emit AvantOrderCleanedUp(_order, avantOrderHash);
    }

    /// @notice Deposits avUSD into the Avant protocol: avUSD → savUSD → Senior Tranche
    /// @param _amount The amount of avUSD to deposit
    /// @param _minSAVUSDAmount The minimum amount of savUSD to receive from staking
    /// @param _minSTShares The minimum amount of Senior Tranche shares to receive
    function depositAVUSD(
        uint256 _amount,
        uint256 _minSAVUSDAmount,
        uint256 _minSTShares
    )
        external
        onlyExecutorMultisig
    {
        require(_amount > 0, NoAVUSDToDeposit());

        // Approve avUSD to be spent by the savUSD vault
        _callFromCurationMultisig(
            address(AVUSD), 0, abi.encodeCall(IERC20.approve, (address(SAVUSD), _amount)), SAVUSD_ROLE_KEY
        );

        // Deposit avUSD into savUSD
        (uint256 savUSDAmount,) = _callFromCurationMultisigAndRecordTokenBalanceIncrease(
            address(SAVUSD),
            0,
            abi.encodeCall(IStakedAvant.deposit, (_amount, address(CURATION_MULTISIG))),
            SAVUSD_ROLE_KEY,
            SAVUSD,
            _minSAVUSDAmount
        );

        // Approve savUSD to be spent by the senior tranche
        _callFromCurationMultisig(
            address(SAVUSD), 0, abi.encodeCall(IERC20.approve, (SENIOR_TRANCHE, savUSDAmount)), DAWN_MARKETS_ROLE_KEY
        );

        // Deposit savUSD into the senior tranche
        _callFromCurationMultisigAndRecordTokenBalanceIncrease(
            SENIOR_TRANCHE,
            0,
            _encodeSeniorTrancheDeposit(savUSDAmount),
            DAWN_MARKETS_ROLE_KEY,
            IERC20(SENIOR_TRANCHE),
            _minSTShares
        );
    }

    /// @notice Redeems ST shares and starts a cooldown on savUSD
    /// @param _stSharesToRedeem The amount of ST shares to redeem
    /// @param _minSAVUSDAmount The minimum amount of savUSD to receive from the senior tranche
    function redeemSTAndCooldownSAVUSD(
        uint256 _stSharesToRedeem,
        uint256 _minSAVUSDAmount
    )
        external
        onlyExecutorMultisig
    {
        require(_stSharesToRedeem > 0, NoSTSharesToRedeem());

        // Redeem ST shares from the senior tranche to get savUSD
        (uint256 savUSDAmount,) = _callFromCurationMultisigAndRecordTokenBalanceIncrease(
            SENIOR_TRANCHE,
            0,
            _encodeSeniorTrancheRedeem(_stSharesToRedeem),
            DAWN_MARKETS_ROLE_KEY,
            SAVUSD,
            _minSAVUSDAmount
        );

        // Start cooldown on savUSD
        _callFromCurationMultisig(
            address(SAVUSD), 0, abi.encodeCall(IStakedAvant.cooldownShares, (savUSDAmount)), SAVUSD_ROLE_KEY
        );
    }

    /// @notice Unstakes savUSD after the cooldown has finished, receiving avUSD
    function unstakeSAVUSD() external onlyExecutorMultisig {
        _callFromCurationMultisig(
            address(SAVUSD), 0, abi.encodeCall(IStakedAvant.unstake, (address(CURATION_MULTISIG))), SAVUSD_ROLE_KEY
        );
    }

    /// @notice Sets the avUSD to USDC conversion rate
    /// @param _avUSDToUSDCConversionRateWAD The avUSD to USDC conversion rate, scaled to WAD precision
    function setAvUSDToUSDCConversionRateWAD(uint256 _avUSDToUSDCConversionRateWAD) external onlyCurationMultisig {
        avUSDToUSDCConversionRateWAD = _avUSDToUSDCConversionRateWAD;
        emit AvUSDToUSDCConversionRateWADSet(_avUSDToUSDCConversionRateWAD);
    }

    /// @notice Validates an EIP 1271 signature
    /// @param _hash The hash of the data to be signed
    /// @return magicValue The EIP 1271 magic value
    function isValidSignature(bytes32 _hash, bytes calldata) external view returns (bytes4 magicValue) {
        if (msg.sender == address(AVANT_MINTING) && isAvantOrderQueued[_hash]) {
            return EIP1271_MAGICVALUE;
        }
        return 0;
    }

    /// @notice Validates an avant order
    /// @dev This function reverts if the order is invalid
    /// @param _order The avant order to validate
    function _validateAvantOrder(IAvantMinting.Order calldata _order) internal view {
        // Validate the order
        // Order.order_type can be either MINT or REDEEM
        // Order.expiry must be in the future
        require(_order.expiry > block.timestamp, InvalidExpiry());
        // Order.nonce must be valid. This reverts if the nonce is invalid.
        AVANT_MINTING.verifyNonce(address(this), _order.nonce);
        // Order.benefactor must be this module.
        // Avant's AvantMinting contract calls benefactor.isValidSignature() for validation, which is handled by the ROY_ST_savUSD_ExecutorModule.
        require(_order.benefactor == address(this), InvalidBenefactor());
        // Order.beneficiary must be the curation multisig
        require(_order.beneficiary == address(CURATION_MULTISIG), InvalidBeneficiary());
        // Order.collateral_asset must be USDC
        require(_order.collateral_asset == address(USDC), InvalidCollateralAsset());
        // Order.collateral_amount must be greater than 0
        require(_order.collateral_amount > 0, InvalidCollateralAmount());
        // Order.avantcoin_amount must be greater than 0
        require(_order.avantcoin_amount > 0, InvalidAvantcoinAmount());
        // Order.collateral_amount and Order.avantcoin_amount must be equivalent
        // Order.collateral_amount (in USDC) / USDC_PRECISION == Order.avantcoin_amount (in AVUSD) / AVUSD_PRECISION * avUSDToUSDCConversionRateWAD / WAD
        require(
            _order.collateral_amount * AVUSD_PRECISION * WAD
                == _order.avantcoin_amount * USDC_PRECISION * avUSDToUSDCConversionRateWAD,
            CollateralAmountAndAvantcoinAmountNotEquivalent()
        );
    }

    /// @notice Encodes the calldata for depositing into the senior tranche
    function _encodeSeniorTrancheDeposit(uint256 _amount) internal view virtual returns (bytes memory) {
        return abi.encodeCall(
            IRoycoVaultTranche.deposit,
            (toTrancheUnits(_amount), address(CURATION_MULTISIG), address(CURATION_MULTISIG))
        );
    }

    /// @notice Encodes the calldata for redeeming from the senior tranche
    function _encodeSeniorTrancheRedeem(uint256 _shares) internal view virtual returns (bytes memory) {
        return abi.encodeWithSignature(
            "redeem(uint256,address,address)", _shares, address(CURATION_MULTISIG), address(CURATION_MULTISIG)
        );
    }
}



// ============================================================
// FILE: lib/safe-smart-account/contracts/libraries/Enum.sol
// ============================================================
// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity >=0.7.0 <0.9.0;

/**
 * @title Enum - Collection of enums used in Safe Smart Account contracts.
 * @author @safe-global/safe-protocol
 */
library Enum {
    enum Operation {
        Call,
        DelegateCall
    }
}



// ============================================================
// FILE: lib/safe-smart-account/contracts/interfaces/IFallbackManager.sol
// ============================================================
// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity >=0.7.0 <0.9.0;

/**
 * @title IFallbackManager - A contract interface managing fallback calls made to this contract.
 * @author @safe-global/safe-protocol
 */
interface IFallbackManager {
    event ChangedFallbackHandler(address indexed handler);

    /**
     * @notice Set Fallback Handler to `handler` for the Safe.
     * @dev 1. Only fallback calls without value and with data will be forwarded.
     *      2. Changing the fallback handler can only be done via a Safe transaction.
     *      3. Cannot be set to the Safe itself.
     *      4. IMPORTANT! SECURITY RISK! The fallback handler can be set to any address and all the calls will be forwarded to it,
     *         bypassing all the Safe's access control mechanisms. When setting the fallback handler, make sure to check the address
     *         is a trusted contract and if it supports state changes, it implements the necessary checks.
     * @param handler contract to handle fallback calls.
     */
    function setFallbackHandler(address handler) external;

    /**
     * @notice Forwards all calls to the fallback handler if set.
     *         Returns empty data if no handler is set.
     * @dev Appends the non-padded caller address to the calldata to be optionally used in the handler
     *      The handler can make use of {HandlerContext} to extract the address.
     *      This is done because in the next call frame the `msg.sender` will be {FallbackManager}'s address
     *      and having the original caller address may enable additional verification scenarios.
     */
    fallback() external;
}



// ============================================================
// FILE: lib/safe-smart-account/contracts/interfaces/IGuardManager.sol
// ============================================================
// SPDX-License-Identifier: LGPL-3.0-only
/* solhint-disable one-contract-per-file */
pragma solidity >=0.7.0 <0.9.0;

/**
 * @title IGuardManager - A contract interface managing transaction guards which perform pre and post-checks on Safe transactions.
 * @author @safe-global/safe-protocol
 */
interface IGuardManager {
    event ChangedGuard(address indexed guard);

    /**
     * @dev Set a guard that checks transactions before execution
     *      This can only be done via a Safe transaction.
     *      ⚠️ IMPORTANT: Since a guard has full power to block Safe transaction execution,
     *        a broken guard can cause a denial of service for the Safe. Make sure to carefully
     *        audit the guard code and design recovery mechanisms.
     * @notice Set Transaction Guard `guard` for the Safe. Make sure you trust the guard.
     * @param guard The address of the guard to be used or the 0 address to disable the guard
     */
    function setGuard(address guard) external;
}



// ============================================================
// FILE: lib/safe-smart-account/contracts/interfaces/IModuleManager.sol
// ============================================================
// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity >=0.7.0 <0.9.0;
import {Enum} from "../libraries/Enum.sol";

/**
 * @title IModuleManager - An interface of contract managing Safe modules
 * @notice Modules are extensions with unlimited access to a Safe that can be added to a Safe by its owners.
           ⚠️ WARNING: Modules are a security risk since they can execute arbitrary transactions, 
           so only trusted and audited modules should be added to a Safe. A malicious module can
           completely takeover a Safe.
 * @author @safe-global/safe-protocol
 */
interface IModuleManager {
    event EnabledModule(address indexed module);
    event DisabledModule(address indexed module);
    event ExecutionFromModuleSuccess(address indexed module);
    event ExecutionFromModuleFailure(address indexed module);
    event ChangedModuleGuard(address indexed moduleGuard);

    /**
     * @notice Enables the module `module` for the Safe.
     * @dev This can only be done via a Safe transaction.
     * @param module Module to be whitelisted.
     */
    function enableModule(address module) external;

    /**
     * @notice Disables the module `module` for the Safe.
     * @dev This can only be done via a Safe transaction.
     * @param prevModule Previous module in the modules linked list.
     * @param module Module to be removed.
     */
    function disableModule(address prevModule, address module) external;

    /**
     * @notice Execute `operation` (0: Call, 1: DelegateCall) to `to` with `value` (Native Token)
     * @param to Destination address of module transaction.
     * @param value Ether value of module transaction.
     * @param data Data payload of module transaction.
     * @param operation Operation type of module transaction.
     * @return success Boolean flag indicating if the call succeeded.
     */
    function execTransactionFromModule(
        address to,
        uint256 value,
        bytes memory data,
        Enum.Operation operation
    ) external returns (bool success);

    /**
     * @notice Execute `operation` (0: Call, 1: DelegateCall) to `to` with `value` (Native Token) and return data
     * @param to Destination address of module transaction.
     * @param value Ether value of module transaction.
     * @param data Data payload of module transaction.
     * @param operation Operation type of module transaction.
     * @return success Boolean flag indicating if the call succeeded.
     * @return returnData Data returned by the call.
     */
    function execTransactionFromModuleReturnData(
        address to,
        uint256 value,
        bytes memory data,
        Enum.Operation operation
    ) external returns (bool success, bytes memory returnData);

    /**
     * @notice Returns if a module is enabled
     * @return True if the module is enabled
     */
    function isModuleEnabled(address module) external view returns (bool);

    /**
     * @notice Returns an array of modules.
     *         If all entries fit into a single page, the next pointer will be 0x1.
     *         If another page is present, next will be the last element of the returned array.
     * @param start Start of the page. Has to be a module or start pointer (0x1 address)
     * @param pageSize Maximum number of modules that should be returned. Has to be > 0
     * @return array Array of modules.
     * @return next Start of the next page.
     */
    function getModulesPaginated(address start, uint256 pageSize) external view returns (address[] memory array, address next);

    /**
     * @dev Set a module guard that checks transactions initiated by the module before execution
     *      This can only be done via a Safe transaction.
     *      ⚠️ IMPORTANT: Since a module guard has full power to block Safe transaction execution initiated via a module,
     *        a broken module guard can cause a denial of service for the Safe modules. Make sure to carefully
     *        audit the module guard code and design recovery mechanisms.
     * @notice Set Module Guard `moduleGuard` for the Safe. Make sure you trust the module guard.
     * @param moduleGuard The address of the module guard to be used or the zero address to disable the module guard.
     */
    function setModuleGuard(address moduleGuard) external;
}



// ============================================================
// FILE: lib/safe-smart-account/contracts/interfaces/INativeCurrencyPaymentFallback.sol
// ============================================================
// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity >=0.7.0 <0.9.0;

/**
 * @title Native Currency Payment Fallback Interface
 * @notice An interface to a contract that can receive native currency payments.
 * @author @safe-global/safe-protocol
 */
interface INativeCurrencyPaymentFallback {
    event SafeReceived(address indexed sender, uint256 value);

    /**
     * @notice Receive function accepts native currency transactions.
     * @dev Emits an event with sender and received value.
     */
    receive() external payable;
}



// ============================================================
// FILE: lib/safe-smart-account/contracts/interfaces/IOwnerManager.sol
// ============================================================
// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity >=0.7.0 <0.9.0;

/**
 * @title IOwnerManager - Interface for contract which manages Safe owners and a threshold to authorize transactions.
 * @author @safe-global/safe-protocol
 */
interface IOwnerManager {
    event AddedOwner(address indexed owner);
    event RemovedOwner(address indexed owner);
    event ChangedThreshold(uint256 threshold);

    /**
     * @notice Adds the owner `owner` to the Safe and updates the threshold to `_threshold`.
     * @dev This can only be done via a Safe transaction.
     * @param owner New owner address.
     * @param _threshold New threshold.
     */
    function addOwnerWithThreshold(address owner, uint256 _threshold) external;

    /**
     * @notice Removes the owner `owner` from the Safe and updates the threshold to `_threshold`.
     * @dev This can only be done via a Safe transaction.
     * @param prevOwner Owner that pointed to the owner to be removed in the linked list
     * @param owner Owner address to be removed.
     * @param _threshold New threshold.
     */
    function removeOwner(address prevOwner, address owner, uint256 _threshold) external;

    /**
     * @notice Replaces the owner `oldOwner` in the Safe with `newOwner`.
     * @dev This can only be done via a Safe transaction.
     * @param prevOwner Owner that pointed to the owner to be replaced in the linked list
     * @param oldOwner Owner address to be replaced.
     * @param newOwner New owner address.
     */
    function swapOwner(address prevOwner, address oldOwner, address newOwner) external;

    /**
     * @notice Changes the threshold of the Safe to `_threshold`.
     * @dev This can only be done via a Safe transaction.
     * @param _threshold New threshold.
     */
    function changeThreshold(uint256 _threshold) external;

    /**
     * @notice Returns the number of required confirmations for a Safe transaction aka the threshold.
     * @return Threshold number.
     */
    function getThreshold() external view returns (uint256);

    /**
     * @notice Returns if `owner` is an owner of the Safe.
     * @return Boolean if `owner` is an owner of the Safe.
     */
    function isOwner(address owner) external view returns (bool);

    /**
     * @notice Returns a list of Safe owners.
     * @return Array of Safe owners.
     */
    function getOwners() external view returns (address[] memory);
}



// ============================================================
// FILE: lib/safe-smart-account/contracts/interfaces/IStorageAccessible.sol
// ============================================================
// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity >=0.7.0 <0.9.0;

/**
 * @title Storage Accessible Interface
 * @author @safe-global/safe-protocol
 */
interface IStorageAccessible {
    /**
     * @notice Reads `length` bytes of storage in the current contract
     * @param offset The offset in the current contract's storage in words to start reading from.
     * @param length The number of words (32 bytes) of data to read.
     * @return The bytes that were read.
     */
    function getStorageAt(uint256 offset, uint256 length) external view returns (bytes memory);

    /**
     * @notice Performs a `DELEGATECALL` to a `targetContract` in the context of self.
     * @dev Internally reverts execution to avoid side effects (making it effectively static).
     *      This method reverts with data equal to `abi.encodePacked(uint256(success), uint256(response.length), bytes(response))`.
     *      Specifically, the return data after a call to this method will be:
     *      `success:uint256 || response.length:uint256 || response:bytes`.
     * @param targetContract Address of the contract containing the code to execute.
     * @param calldataPayload Calldata that should be sent to the target contract (encoded method name and arguments).
     */
    function simulateAndRevert(address targetContract, bytes memory calldataPayload) external;
}



// ============================================================
// FILE: src/libraries/Types.sol
// ============================================================
// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

import { NAV_UNIT, TRANCHE_UNIT } from "./Units.sol";

/// @title TrancheType
/// @dev Defines the two types of Royco tranches deployed per market.
enum TrancheType {
    SENIOR,
    JUNIOR
}

/// @title AssetClaims
/// @dev A struct representing claims on senior tranche assets, junior tranche assets, and NAV
struct AssetClaims {
    TRANCHE_UNIT stAssets;
    TRANCHE_UNIT jtAssets;
    NAV_UNIT nav;
}



// ============================================================
// FILE: src/interfaces/tranche/IRoycoVaultTrancheCommon.sol
// ============================================================
// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

import { IERC20 } from "../../../lib/openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";
import { TrancheType } from "../../libraries/Types.sol";

/// @title IRoycoVaultTrancheCommon
/// @notice Common interface for Royco Vault Tranches
interface IRoycoVaultTrancheCommon is IERC20 {
    /// @notice Returns the type of the tranche
    function TRANCHE_TYPE() external view returns (TrancheType);

    /// @notice Returns the address of the tranche's deposit asset
    function asset() external view returns (address);
}



// ============================================================
// FILE: lib/openzeppelin-contracts/contracts/interfaces/IERC1271.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.4.0) (interfaces/IERC1271.sol)

pragma solidity >=0.5.0;

/**
 * @dev Interface of the ERC-1271 standard signature validation method for
 * contracts as defined in https://eips.ethereum.org/EIPS/eip-1271[ERC-1271].
 */
interface IERC1271 {
    /**
     * @dev Should return whether the signature provided is valid for the provided data
     * @param hash      Hash of the data to be signed
     * @param signature Signature byte array associated with `hash`
     */
    function isValidSignature(bytes32 hash, bytes calldata signature) external view returns (bytes4 magicValue);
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
// FILE: lib/openzeppelin-contracts/contracts/token/ERC20/extensions/IERC20Metadata.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v5.4.0) (token/ERC20/extensions/IERC20Metadata.sol)

pragma solidity >=0.6.2;

import {IERC20} from "../IERC20.sol";

/**
 * @dev Interface for the optional metadata functions from the ERC-20 standard.
 */
interface IERC20Metadata is IERC20 {
    /**
     * @dev Returns the name of the token.
     */
    function name() external view returns (string memory);

    /**
     * @dev Returns the symbol of the token.
     */
    function symbol() external view returns (string memory);

    /**
     * @dev Returns the decimals places of the token.
     */
    function decimals() external view returns (uint8);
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
// FILE: src/Constants.sol
// ============================================================
// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

uint256 constant WAD = 1e18;



// ============================================================
// FILE: src/interfaces/avant/IAvantMinting.sol
// ============================================================
/// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

interface IAvantMinting {
    /// @notice Event emitted when contract receives ETH
    event Received(address, uint256);

    /// @notice Event emitted when avantCoin is minted
    event Mint(
        address indexed minter,
        address indexed benefactor,
        address indexed beneficiary,
        address collateral_asset,
        uint256 collateral_amount,
        uint256 avantcoin_amount
    );

    /// @notice Event emitted when funds are redeemed
    event Redeem(
        address indexed redeemer,
        address indexed benefactor,
        address indexed beneficiary,
        address collateral_asset,
        uint256 collateral_amount,
        uint256 avantcoin_amount
    );

    /// @notice Event emitted when a supported asset is added
    event AssetAdded(address indexed asset);

    /// @notice Event emitted when a supported asset is removed
    event AssetRemoved(address indexed asset);

    // @notice Event emitted when a custodian address is added
    event CustodianAddressAdded(address indexed custodian);

    // @notice Event emitted when a custodian address is removed
    event CustodianAddressRemoved(address indexed custodian);

    /// @notice Event emitted when assets are moved to custody provider wallet
    event CustodyTransfer(address indexed wallet, address indexed asset, uint256 amount);

    /// @notice Event emitted when avantCoin is set
    event AvantCoinSet(address indexed avantCoin);

    /// @notice Event emitted when the max mint per block is changed
    event MaxMintPerBlockChanged(uint256 oldMaxMintPerBlock, uint256 newMaxMintPerBlock);

    /// @notice Event emitted when the max redeem per block is changed
    event MaxRedeemPerBlockChanged(uint256 oldMaxRedeemPerBlock, uint256 newMaxRedeemPerBlock);

    /// @notice Event emitted when a delegated signer is added, enabling it to sign orders on behalf of another address
    event DelegatedSignerAdded(address indexed signer, address indexed delegator);

    /// @notice Event emitted when a delegated signer is removed
    event DelegatedSignerRemoved(address indexed signer, address indexed delegator);

    /// @notice Event emitted when a delegated signer is initiated
    event DelegatedSignerInitiated(address indexed signer, address indexed delegator);

    enum OrderType {
        MINT,
        REDEEM
    }

    enum SignatureType {
        EIP712,
        EIP1271
    }

    enum DelegatedSignerStatus {
        REJECTED,
        PENDING,
        ACCEPTED
    }

    struct Signature {
        SignatureType signature_type;
        bytes signature_bytes;
    }

    struct Route {
        address[] addresses;
        uint256[] ratios;
    }

    struct Order {
        OrderType order_type;
        uint256 expiry;
        uint256 nonce;
        address benefactor;
        address beneficiary;
        address collateral_asset;
        uint256 collateral_amount;
        uint256 avantcoin_amount;
    }

    error InvalidAddress();
    error InvalidAvantCoinAddress();
    error InvalidZeroAddress();
    error InvalidAssetAddress();
    error InvalidCustodianAddress();
    error InvalidOrder();
    error InvalidAmount();
    error InvalidRoute();
    error UnsupportedAsset();
    error NoAssetsProvided();
    error InvalidCollateralToStablecoinRatio();
    error InvalidSignature();
    error InvalidEIP712Signature();
    error InvalidEIP1271Signature();
    error InvalidNonce();
    error SignatureExpired();
    error TransferFailed();
    error MaxMintPerBlockExceeded();
    error MaxRedeemPerBlockExceeded();
    error DelegationNotInitiated();

    function addSupportedAsset(address asset) external;

    function hashOrder(Order calldata order) external view returns (bytes32);

    function verifyOrder(Order calldata order, Signature calldata signature) external view returns (bytes32);

    function verifyRoute(Route calldata route) external view returns (bool);

    function verifyNonce(address sender, uint256 nonce) external view returns (uint256, uint256, uint256);

    function mint(Order calldata order, Route calldata route, Signature calldata signature) external;

    function redeem(Order calldata order, Signature calldata signature) external;
}



// ============================================================
// FILE: src/interfaces/avant/IStakedAvant.sol
// ============================================================
/// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

import { IERC20 } from "../../../lib/openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";

interface IStakedAvant is IERC20 {
    /// @notice Deposit avUSD to receive savUSD shares (ERC-4626)
    /// @param assets Amount of avUSD to deposit
    /// @param receiver Address to receive the savUSD shares
    /// @return shares Amount of savUSD shares minted
    function deposit(uint256 assets, address receiver) external returns (uint256 shares);

    /// @notice Redeem savUSD shares and start a cooldown to claim the underlying avUSD
    /// @param shares Amount of savUSD shares to redeem
    /// @return assets Amount of avUSD that will be claimable after cooldown
    function cooldownShares(uint256 shares) external returns (uint256 assets);

    /// @notice Claim the avUSD after the cooldown has finished
    /// @param receiver Address to receive the avUSD
    function unstake(address receiver) external;
}



// ============================================================
// FILE: src/interfaces/tranche/IRoycoVaultTranche.sol
// ============================================================
// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

import { AssetClaims } from "../../libraries/Types.sol";
import { TRANCHE_UNIT } from "../../libraries/Units.sol";
import { IRoycoVaultTrancheCommon } from "./IRoycoVaultTrancheCommon.sol";

/// @title IRoycoVaultTranche
/// @notice Minimal interface for Royco Dawn V1 Senior Tranches used by executor modules
interface IRoycoVaultTranche is IRoycoVaultTrancheCommon {
    /// @notice Deposits assets into the tranche
    /// @param _assets The amount of assets to deposit (in tranche units)
    /// @param _receiver The address to receive the minted shares
    /// @param _controller The controller of the request
    /// @return shares The number of shares minted
    /// @return metadata Format-prefixed metadata or empty bytes
    function deposit(
        TRANCHE_UNIT _assets,
        address _receiver,
        address _controller
    )
        external
        returns (uint256 shares, bytes memory metadata);

    /// @notice Redeems shares from the tranche
    /// @param _shares The number of shares to redeem
    /// @param _receiver The address to receive the redeemed assets
    /// @param _controller The controller of the request
    /// @return claims The breakdown of assets redeemed
    /// @return metadata Format-prefixed metadata or empty bytes
    function redeem(
        uint256 _shares,
        address _receiver,
        address _controller
    )
        external
        returns (AssetClaims memory claims, bytes memory metadata);

    /// @notice Redeems shares from the tranche
    /// @param _shares The number of shares to redeem
    /// @param _receiver The address to receive the redeemed assets
    /// @param _controller The controller of the request
    /// @param _requestId The request ID
    /// @return claims The breakdown of assets redeemed
    /// @return metadata Format-prefixed metadata or empty bytes
    function redeem(
        uint256 _shares,
        address _receiver,
        address _controller,
        uint256 _requestId
    )
        external
        returns (AssetClaims memory claims, bytes memory metadata);

    function requestRedeem(
        uint256 _shares,
        address _receiver,
        address _owner
    )
        external
        returns (uint256 requestId, bytes memory data);
}



// ============================================================
// FILE: src/libraries/Units.sol
// ============================================================
// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

/// @notice Unit for tranche asset amounts (native token units for a specific tranche)
type TRANCHE_UNIT is uint256;

/// @notice Common unit of account for Royco NAV values
type NAV_UNIT is uint256;

function toTrancheUnits(uint256 _assets) pure returns (TRANCHE_UNIT) {
    return TRANCHE_UNIT.wrap(_assets);
}

function toUint256(TRANCHE_UNIT _units) pure returns (uint256) {
    return TRANCHE_UNIT.unwrap(_units);
}



// ============================================================
// FILE: src/modules/base/BaseSeniorTrancheExecutionModule.sol
// ============================================================
// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

import { ISafe } from "../../../lib/safe-smart-account/contracts/interfaces/ISafe.sol";
import { IRoycoVaultTrancheCommon } from "../../interfaces/tranche/IRoycoVaultTrancheCommon.sol";
import { IZodiacRoles } from "../../interfaces/zodiac/IZodiacRoles.sol";
import { TrancheType } from "../../libraries/Types.sol";
import { BaseExecutionModule } from "./BaseExecutionModule.sol";

/// @title BaseSeniorTrancheExecutionModule
/// @notice Extends BaseExecutionModule with Senior Tranche support for modules that route through a Royco Senior Tranche
/// @dev Stores the senior tranche as a plain address so both V1 and V2 tranche modules can inherit from this base
abstract contract BaseSeniorTrancheExecutionModule is BaseExecutionModule {
    address public immutable SENIOR_TRANCHE;

    error SeniorTrancheMustBeSenior();

    constructor(
        ISafe _executorMultisig,
        ISafe _curationMultisig,
        IZodiacRoles _curationMultisigRolesModule,
        address _seniorTranche,
        uint256 _expectedChainId
    )
        BaseExecutionModule(_executorMultisig, _curationMultisig, _curationMultisigRolesModule)
    {
        require(block.chainid == _expectedChainId, UnsupportedChainId());
        require(
            IRoycoVaultTrancheCommon(_seniorTranche).TRANCHE_TYPE() == TrancheType.SENIOR, SeniorTrancheMustBeSenior()
        );
        SENIOR_TRANCHE = _seniorTranche;
    }

    /// @notice Returns the deposit asset of the senior tranche
    function _seniorTrancheAsset() internal view returns (address) {
        return IRoycoVaultTrancheCommon(SENIOR_TRANCHE).asset();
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
// FILE: src/modules/base/BaseExecutionModule.sol
// ============================================================
// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

import { IERC20 } from "../../../lib/openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";
import { SafeERC20 } from "../../../lib/openzeppelin-contracts/contracts/token/ERC20/utils/SafeERC20.sol";
import { ISafe } from "../../../lib/safe-smart-account/contracts/interfaces/ISafe.sol";
import { Enum } from "../../../lib/safe-smart-account/contracts/libraries/Enum.sol";
import { IZodiacRoles } from "../../interfaces/zodiac/IZodiacRoles.sol";

/// @title BaseExecutionModule
/// @notice A base contract for execution modules that can be used to execute transactions from the executor multisig to the curation multisig
/// @dev This module is installed on the executor multisig
/// @dev It is assumed that the curation multisig has a Zodiac Roles module installed, and has permissions configured for the executor multisig
abstract contract BaseExecutionModule {
    using SafeERC20 for IERC20;

    ISafe public immutable EXECUTOR_MULTISIG;
    IZodiacRoles public immutable CURATION_MULTISIG_ROLES_MODULE;
    ISafe public immutable CURATION_MULTISIG;
    IERC20 public immutable USDC;

    error OnlyExecutorMultisig();
    error OnlyCurationMultisig();
    error OnlyExecutorOrCurationMultisig();
    error TransferFailed(bytes returnData);
    error ModuleTransactionFailed(bytes returnData);
    error UnsupportedChainId();
    error InsufficientBalanceReceived(IERC20 token, uint256 received, uint256 minimum);

    event ExecutedFromCurationMultisig(
        address indexed to, uint256 indexed value, bytes data, bytes returnData, bytes32 roleKey
    );

    constructor(ISafe _executorMultisig, ISafe _curationMultisig, IZodiacRoles _curationMultisigRolesModule) {
        EXECUTOR_MULTISIG = _executorMultisig;
        CURATION_MULTISIG = _curationMultisig;
        CURATION_MULTISIG_ROLES_MODULE = _curationMultisigRolesModule;

        if (block.chainid == 1) {
            USDC = IERC20(0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48);
        } else if (block.chainid == 43_114) {
            USDC = IERC20(0xB97EF9Ef8734C71904D8002F8b6Bc66Dd9c48a6E);
        } else {
            revert UnsupportedChainId();
        }
    }

    // forge-lint:disable-next-item(unwrapped-modifier-logic)
    modifier onlyExecutorMultisig() {
        require(msg.sender == address(EXECUTOR_MULTISIG), OnlyExecutorMultisig());
        _;
    }

    // forge-lint:disable-next-item(unwrapped-modifier-logic)
    modifier onlyCurationMultisig() {
        require(msg.sender == address(CURATION_MULTISIG), OnlyCurationMultisig());
        _;
    }

    // forge-lint:disable-next-item(unwrapped-modifier-logic)
    modifier onlyExecutorOrCurationMultisig() {
        require(
            msg.sender == address(EXECUTOR_MULTISIG) || msg.sender == address(CURATION_MULTISIG),
            OnlyExecutorOrCurationMultisig()
        );
        _;
    }

    /// @notice Transfers funds to the curation multisig
    /// @param _asset The asset to transfer
    /// @param _amount The amount to transfer
    function transferFundsToCurationMultisig(IERC20 _asset, uint256 _amount) external onlyExecutorOrCurationMultisig {
        if (address(_asset) == address(0)) {
            (bool success, bytes memory returnData) = address(CURATION_MULTISIG).call{ value: _amount }("");
            require(success, TransferFailed(returnData));
        } else {
            _asset.safeTransfer(address(CURATION_MULTISIG), _amount);
        }
    }

    /// @notice Calls a function from the curation multisig, records the balance increase of a token, and enforces a minimum amount
    /// @param _to The address to call
    /// @param _value The value to send
    /// @param _data The data to send
    /// @param _roleKey The role key to use
    /// @param _receivedToken The token to track the balance increase of
    /// @param _minAmountOut The minimum balance increase required
    /// @return balanceIncrease The balance increase of the token on the curation multisig
    /// @return returnData The return data from the call
    function _callFromCurationMultisigAndRecordTokenBalanceIncrease(
        address _to,
        uint256 _value,
        bytes memory _data,
        bytes32 _roleKey,
        IERC20 _receivedToken,
        uint256 _minAmountOut
    )
        internal
        onlyExecutorMultisig
        returns (uint256 balanceIncrease, bytes memory returnData)
    {
        uint256 balanceBefore = _receivedToken.balanceOf(address(CURATION_MULTISIG));
        returnData = _callFromCurationMultisig(_to, _value, _data, _roleKey);
        balanceIncrease = _receivedToken.balanceOf(address(CURATION_MULTISIG)) - balanceBefore;
        require(
            balanceIncrease >= _minAmountOut,
            InsufficientBalanceReceived(_receivedToken, balanceIncrease, _minAmountOut)
        );
    }

    /// @notice Calls a function from the curation multisig using the curation multisig roles module, through the executor multisig
    /// @param _to The address to call
    /// @param _value The value to send
    /// @param _data The data to send
    /// @param _roleKey The role key to use
    /// @return returnData The return data from the call
    function _callFromCurationMultisig(
        address _to,
        uint256 _value,
        bytes memory _data,
        bytes32 _roleKey
    )
        internal
        onlyExecutorMultisig
        returns (bytes memory returnData)
    {
        // Encode the call to the curation multisig roles module
        bytes memory executorToCurationRolesModuleData = abi.encodeCall(
            CURATION_MULTISIG_ROLES_MODULE.execTransactionWithRoleReturnData,
            (_to, _value, _data, Enum.Operation.Call, _roleKey, true)
        );

        // Execute the call to the curation multisig roles module through the executor multisig
        bool success;
        (success, returnData) = EXECUTOR_MULTISIG.execTransactionFromModuleReturnData(
            address(CURATION_MULTISIG_ROLES_MODULE), 0, executorToCurationRolesModuleData, Enum.Operation.Call
        );

        require(success, ModuleTransactionFailed(returnData));

        emit ExecutedFromCurationMultisig(_to, _value, _data, returnData, _roleKey);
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

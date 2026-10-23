// SPDX-License-Identifier: UNLICENSED
// Flattened source downloaded from Etherscan
// Address: 0x129732182df6394071c81e75cbc4178e09da4974
// Contract Name: LimitOrderFacet



// ============================================================
// FILE: @openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts v4.4.1 (token/ERC20/extensions/IERC20Metadata.sol)

pragma solidity ^0.8.0;

import "../IERC20.sol";

/**
 * @dev Interface for the optional metadata functions from the ERC20 standard.
 *
 * _Available since v4.1._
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
// FILE: @openzeppelin/contracts/token/ERC20/IERC20.sol
// ============================================================
// SPDX-License-Identifier: MIT
// OpenZeppelin Contracts (last updated v4.9.0) (token/ERC20/IERC20.sol)

pragma solidity ^0.8.0;

/**
 * @dev Interface of the ERC20 standard as defined in the EIP.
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
     * @dev Returns the amount of tokens in existence.
     */
    function totalSupply() external view returns (uint256);

    /**
     * @dev Returns the amount of tokens owned by `account`.
     */
    function balanceOf(address account) external view returns (uint256);

    /**
     * @dev Moves `amount` tokens from the caller's account to `to`.
     *
     * Returns a boolean value indicating whether the operation succeeded.
     *
     * Emits a {Transfer} event.
     */
    function transfer(address to, uint256 amount) external returns (bool);

    /**
     * @dev Returns the remaining number of tokens that `spender` will be
     * allowed to spend on behalf of `owner` through {transferFrom}. This is
     * zero by default.
     *
     * This value changes when {approve} or {transferFrom} are called.
     */
    function allowance(address owner, address spender) external view returns (uint256);

    /**
     * @dev Sets `amount` as the allowance of `spender` over the caller's tokens.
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
    function approve(address spender, uint256 amount) external returns (bool);

    /**
     * @dev Moves `amount` tokens from `from` to `to` using the
     * allowance mechanism. `amount` is then deducted from the caller's
     * allowance.
     *
     * Returns a boolean value indicating whether the operation succeeded.
     *
     * Emits a {Transfer} event.
     */
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
}



// ============================================================
// FILE: @uniswap/v2-core/contracts/interfaces/IUniswapV2Factory.sol
// ============================================================
pragma solidity >=0.5.0;

interface IUniswapV2Factory {
    event PairCreated(address indexed token0, address indexed token1, address pair, uint);

    function feeTo() external view returns (address);
    function feeToSetter() external view returns (address);

    function getPair(address tokenA, address tokenB) external view returns (address pair);
    function allPairs(uint) external view returns (address pair);
    function allPairsLength() external view returns (uint);

    function createPair(address tokenA, address tokenB) external returns (address pair);

    function setFeeTo(address) external;
    function setFeeToSetter(address) external;
}



// ============================================================
// FILE: @uniswap/v2-core/contracts/interfaces/IUniswapV2Pair.sol
// ============================================================
pragma solidity >=0.5.0;

interface IUniswapV2Pair {
    event Approval(address indexed owner, address indexed spender, uint value);
    event Transfer(address indexed from, address indexed to, uint value);

    function name() external pure returns (string memory);
    function symbol() external pure returns (string memory);
    function decimals() external pure returns (uint8);
    function totalSupply() external view returns (uint);
    function balanceOf(address owner) external view returns (uint);
    function allowance(address owner, address spender) external view returns (uint);

    function approve(address spender, uint value) external returns (bool);
    function transfer(address to, uint value) external returns (bool);
    function transferFrom(address from, address to, uint value) external returns (bool);

    function DOMAIN_SEPARATOR() external view returns (bytes32);
    function PERMIT_TYPEHASH() external pure returns (bytes32);
    function nonces(address owner) external view returns (uint);

    function permit(address owner, address spender, uint value, uint deadline, uint8 v, bytes32 r, bytes32 s) external;

    event Mint(address indexed sender, uint amount0, uint amount1);
    event Burn(address indexed sender, uint amount0, uint amount1, address indexed to);
    event Swap(
        address indexed sender,
        uint amount0In,
        uint amount1In,
        uint amount0Out,
        uint amount1Out,
        address indexed to
    );
    event Sync(uint112 reserve0, uint112 reserve1);

    function MINIMUM_LIQUIDITY() external pure returns (uint);
    function factory() external view returns (address);
    function token0() external view returns (address);
    function token1() external view returns (address);
    function getReserves() external view returns (uint112 reserve0, uint112 reserve1, uint32 blockTimestampLast);
    function price0CumulativeLast() external view returns (uint);
    function price1CumulativeLast() external view returns (uint);
    function kLast() external view returns (uint);

    function mint(address to) external returns (uint liquidity);
    function burn(address to) external returns (uint amount0, uint amount1);
    function swap(uint amount0Out, uint amount1Out, address to, bytes calldata data) external;
    function skim(address to) external;
    function sync() external;

    function initialize(address, address) external;
}



// ============================================================
// FILE: @uniswap/v2-periphery/contracts/interfaces/IUniswapV2Router01.sol
// ============================================================
pragma solidity >=0.6.2;

interface IUniswapV2Router01 {
    function factory() external pure returns (address);
    function WETH() external pure returns (address);

    function addLiquidity(
        address tokenA,
        address tokenB,
        uint amountADesired,
        uint amountBDesired,
        uint amountAMin,
        uint amountBMin,
        address to,
        uint deadline
    ) external returns (uint amountA, uint amountB, uint liquidity);
    function addLiquidityETH(
        address token,
        uint amountTokenDesired,
        uint amountTokenMin,
        uint amountETHMin,
        address to,
        uint deadline
    ) external payable returns (uint amountToken, uint amountETH, uint liquidity);
    function removeLiquidity(
        address tokenA,
        address tokenB,
        uint liquidity,
        uint amountAMin,
        uint amountBMin,
        address to,
        uint deadline
    ) external returns (uint amountA, uint amountB);
    function removeLiquidityETH(
        address token,
        uint liquidity,
        uint amountTokenMin,
        uint amountETHMin,
        address to,
        uint deadline
    ) external returns (uint amountToken, uint amountETH);
    function removeLiquidityWithPermit(
        address tokenA,
        address tokenB,
        uint liquidity,
        uint amountAMin,
        uint amountBMin,
        address to,
        uint deadline,
        bool approveMax, uint8 v, bytes32 r, bytes32 s
    ) external returns (uint amountA, uint amountB);
    function removeLiquidityETHWithPermit(
        address token,
        uint liquidity,
        uint amountTokenMin,
        uint amountETHMin,
        address to,
        uint deadline,
        bool approveMax, uint8 v, bytes32 r, bytes32 s
    ) external returns (uint amountToken, uint amountETH);
    function swapExactTokensForTokens(
        uint amountIn,
        uint amountOutMin,
        address[] calldata path,
        address to,
        uint deadline
    ) external returns (uint[] memory amounts);
    function swapTokensForExactTokens(
        uint amountOut,
        uint amountInMax,
        address[] calldata path,
        address to,
        uint deadline
    ) external returns (uint[] memory amounts);
    function swapExactETHForTokens(uint amountOutMin, address[] calldata path, address to, uint deadline)
        external
        payable
        returns (uint[] memory amounts);
    function swapTokensForExactETH(uint amountOut, uint amountInMax, address[] calldata path, address to, uint deadline)
        external
        returns (uint[] memory amounts);
    function swapExactTokensForETH(uint amountIn, uint amountOutMin, address[] calldata path, address to, uint deadline)
        external
        returns (uint[] memory amounts);
    function swapETHForExactTokens(uint amountOut, address[] calldata path, address to, uint deadline)
        external
        payable
        returns (uint[] memory amounts);

    function quote(uint amountA, uint reserveA, uint reserveB) external pure returns (uint amountB);
    function getAmountOut(uint amountIn, uint reserveIn, uint reserveOut) external pure returns (uint amountOut);
    function getAmountIn(uint amountOut, uint reserveIn, uint reserveOut) external pure returns (uint amountIn);
    function getAmountsOut(uint amountIn, address[] calldata path) external view returns (uint[] memory amounts);
    function getAmountsIn(uint amountOut, address[] calldata path) external view returns (uint[] memory amounts);
}



// ============================================================
// FILE: contracts/facets/base/interfaces/IDiamondCut.sol
// ============================================================
// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.21;

/**
 * @title DiamondCut Facet Interface
 * @dev Interface for DiamondCut Facet responsible for adding/removing/replace facets in Barz
 * @author David Yongjun Kim (@Powerstream3604)
 */
interface IDiamondCut {
    error DiamondCutFacet__InvalidRouteWithGuardian();
    error DiamondCutFacet__InvalidArrayLength();
    error DiamondCutFacet__InsufficientApprovers();
    error DiamondCutFacet__InvalidApprover();
    error DiamondCutFacet__InvalidApproverSignature();
    error DiamondCutFacet__InvalidApprovalValidationPeriod();
    error DiamondCutFacet__CannotRevokeUnapproved();
    error DiamondCutFacet__GuardianApprovalNotRequired();
    error DiamondCutFacet__LackOfOwnerApproval();
    error DiamondCutFacet__OwnerAlreadyApproved();
    error DiamondCutFacet__DuplicateApproval();

    event DiamondCutApproved(
        FacetCut[] diamondCut,
        address init,
        bytes initCalldata
    );
    event DiamondCutApprovalRevoked(
        FacetCut[] diamondCut,
        address init,
        bytes initCalldata
    );

    event SupportsInterfaceUpdated(bytes4 interfaceId, bool _lag);

    enum FacetCutAction {
        Add,
        Replace,
        Remove
    }
    // Add=0, Replace=1, Remove=2

    struct FacetCut {
        address facetAddress;
        FacetCutAction action;
        bytes4[] functionSelectors;
    }

    /// @notice Add/replace/remove any number of functions and optionally execute
    ///         a function with delegatecall
    /// @param diamondCut Contains the facet addresses and function selectors
    /// @param init The address of the contract or facet to execute _calldata
    /// @param _calldata A function call, including function selector and arguments
    ///                  _calldata is executed with delegatecall on _init
    function diamondCut(
        FacetCut[] calldata diamondCut,
        address init,
        bytes calldata _calldata
    ) external;

    function updateSupportsInterface(bytes4 interfaceId, bool flag) external;

    function diamondCutWithGuardian(
        FacetCut[] calldata diamondCut,
        address init,
        bytes calldata _calldata,
        address[] calldata approvers,
        bytes[] calldata signatures
    ) external;

    function approveDiamondCut(
        FacetCut[] calldata diamondCut,
        address init,
        bytes calldata _calldata
    ) external;

    function revokeDiamondCutApproval(
        FacetCut[] calldata diamondCut,
        address init,
        bytes calldata _calldata
    ) external;

    function getDiamondCutApprovalCountWithTimeValidity(
        bytes32 diamondCutHash
    ) external view returns (uint256);

    function getOwnerCutApprovalWithTimeValidity(
        bytes32 diamondCutHash
    ) external view returns (bool);

    function isCutApproved(
        bytes32 diamondCutHash,
        address approver
    ) external view returns (bool);

    function getDiamondCutHash(
        FacetCut[] calldata diamondCut,
        address init,
        bytes calldata _calldata
    ) external view returns (bytes32);

    function getDiamondCutNonce() external view returns (uint128);
}



// ============================================================
// FILE: contracts/facets/base/interfaces/IDiamondLoupe.sol
// ============================================================
// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.21;

// A loupe is a small magnifying glass used to look at diamonds.
// These functions look at diamonds
interface IDiamondLoupe {
    /// These functions are expected to be called frequently
    /// by tools.

    struct Facet {
        address facetAddress;
        bytes4[] functionSelectors;
    }

    /// @notice Gets all facet addresses and their four byte function selectors.
    /// @return facets_ Facet
    function facets() external view returns (Facet[] memory facets_);

    /// @notice Gets all the function selectors supported by a specific facet.
    /// @param _facet The facet address.
    /// @return facetFunctionSelectors_
    function facetFunctionSelectors(
        address _facet
    ) external view returns (bytes4[] memory facetFunctionSelectors_);

    /// @notice Get all the facet addresses used by a diamond.
    /// @return facetAddresses_
    function facetAddresses()
        external
        view
        returns (address[] memory facetAddresses_);

    /// @notice Gets the facet that supports the given selector.
    /// @dev If facet is not found return address(0).
    /// @param _functionSelector The function selector.
    /// @return facetAddress_ The facet address.
    function facetAddress(
        bytes4 _functionSelector
    ) external view returns (address facetAddress_);
}



// ============================================================
// FILE: contracts/facets/interfaces/ILimitOrderFacet.sol
// ============================================================
// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.21;

interface ILimitOrderFacet {
    error LimitOrderFacet__ValidateCallFailure();
    error LimitOrderFacet__InvalidChainId();
    error LimitOrderFacet__InvalidWallet();
    error LimitOrderFacet__InvalidTimestamp();
    error LimitOrderFacet__InvalidSignature();
    error LimitOrderFacet__InvalidCounter();
    error LimitOrderFacet__InvalidOrder();
    error LimitOrderFacet__ZeroAmount();
    error LimitOrderFacet__InvalidAmount();
    error LimitOrderFacet__InsufficientBalance();
    error LimitOrderFacet__InvalidPrice();
    error LimitOrderFacet__NativeTokenTransferFailure();
    error LimitOrderFacet__InvalidMarketPrice();
    error LimitOrderFacet__InvalidCallToSingleton();
    error LimitOrderFacet__InvalidOrderHash();
    event OrderSettled(address indexed wallet, bytes32 indexed orderHash, uint256 amountsOut);
    event OrderCanceled(address indexed wallet, bytes32 indexed orderHash);
    event AllOrderCanceled(address indexed wallet, uint256 counter);
}



// ============================================================
// FILE: contracts/facets/interfaces/Order.sol
// ============================================================
// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.21;

struct Order {
    address wallet;
    address tokenFrom;
    address tokenTo;
    uint256 amount;
    uint256 triggerPrice;
    uint64 maxFlexibility;
    uint64 maxSlippage;
    uint64 startTime;
    uint64 endTime;
    bytes32 salt;
    uint256 counter;
    uint256 chainId;
    uint256 fee;
    bytes signature;
}



// ============================================================
// FILE: contracts/facets/LimitOrderFacet.sol
// ============================================================
// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.21;

import {IUniswapV2Router01} from "@uniswap/v2-periphery/contracts/interfaces/IUniswapV2Router01.sol";
import {IUniswapV2Factory} from "@uniswap/v2-core/contracts/interfaces/IUniswapV2Factory.sol";
import {IUniswapV2Pair} from "@uniswap/v2-core/contracts/interfaces/IUniswapV2Pair.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {LibDiamond} from "../libraries/LibDiamond.sol";
import {LibLimitOrderStorage, LimitOrderStorage} from "../libraries/LibLimitOrderStorage.sol";
import {Order} from "./interfaces/Order.sol";
import {ILimitOrderFacet} from "./interfaces/ILimitOrderFacet.sol";

contract LimitOrderFacet is ILimitOrderFacet {
    // EIP-712 Domain
    bytes32 public constant DOMAIN_TYPEHASH =
        keccak256(
            "EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"
        );
    bytes32 public constant ORDER_TYPEHASH =
        keccak256(
            "Order(address wallet,address tokenFrom,address tokenTo,uint256 amount,uint256 triggerPrice,uint128 maxFlexibility,uint128 maxSlippage,uint128 startTime,uint128 endTime,bytes32 salt,uint256 counter,uint256 chainId,uint256 fee)"
        );

    IUniswapV2Router01 public immutable UNISWAP_ROUTER;
    IUniswapV2Factory public immutable UNISWAP_FACTORY;
    uint256 public constant basePoint = 10000; // e.g., 50 = 0.5%
    address public immutable WNativeToken;
    address public immutable Treasury;
    address private immutable self;

    modifier onlyDelegateCall() {
        if (address(this) == self)
            revert LimitOrderFacet__InvalidCallToSingleton();
        _;
    }

    constructor(address _uniswapRouter, address _uniswapFactory, address _wnativeToken, address _treasury) {
        UNISWAP_ROUTER = IUniswapV2Router01(_uniswapRouter);
        UNISWAP_FACTORY = IUniswapV2Factory(_uniswapFactory);
        WNativeToken = _wnativeToken;
        Treasury = _treasury;
        self = address(this);
    }

    function settleOrder(Order calldata order) external onlyDelegateCall {
        bytes32 orderHash = getOrderHash(order);
        LimitOrderStorage storage ls = LibLimitOrderStorage.limitOrderStorage();
        if (ls.isInvalid[orderHash] == 1)
            revert LimitOrderFacet__InvalidOrderHash();
        if (!validateOrder(order)) revert LimitOrderFacet__InvalidOrder();

        ls.isInvalid[orderHash] = 1;
        ++ls.counter;

        uint256 feeAmount = order.amount * order.fee / basePoint;
        uint256 orderAmount = order.amount - feeAmount;

        uint256 minAmount = order.triggerPrice -
            ((order.triggerPrice * order.maxSlippage) / basePoint);
        uint256 amountsOut;
        if (order.tokenFrom != address(0)) {
            IERC20(order.tokenFrom).transfer(Treasury, feeAmount);
            IERC20(order.tokenFrom).approve(
                address(UNISWAP_ROUTER),
                orderAmount
            );
            address[] memory path = new address[](2);
            path[0] = order.tokenFrom;
            path[1] = order.tokenTo;
            validatePrice(
                order.triggerPrice,
                orderAmount,
                order.maxFlexibility,
                path
            );
            uint256 outputTokenAmount = UNISWAP_ROUTER.getAmountsOut(orderAmount, path)[1];
            amountsOut = UNISWAP_ROUTER.swapExactTokensForTokens(
                orderAmount,
                minAmount,
                path,
                address(this),
                block.timestamp
            )[1];
            if (amountsOut != outputTokenAmount) revert LimitOrderFacet__InvalidAmount();
        } else {
            _sendNativeToken(Treasury, feeAmount);
            address[] memory path = new address[](2);
            path[0] = WNativeToken;
            path[1] = order.tokenTo;
            validatePrice(
                order.triggerPrice,
                orderAmount,
                order.maxFlexibility,
                path
            );
            uint256 outputTokenAmount = UNISWAP_ROUTER.getAmountsOut(orderAmount, path)[1];
            amountsOut = UNISWAP_ROUTER.swapExactETHForTokens{value: orderAmount}(
                minAmount,
                path,
                address(this),
                block.timestamp
            )[1];
            if (amountsOut != outputTokenAmount) revert LimitOrderFacet__InvalidAmount();
        }
        emit OrderSettled(address(this), orderHash, amountsOut);
    }

    function cancelOrder(bytes32 _orderHash) external {
        LibDiamond.enforceIsSelf();
        LibLimitOrderStorage.limitOrderStorage().isInvalid[_orderHash] = 1;
        emit OrderCanceled(address(this), _orderHash);
    }

    function cancelAllOrder() external {
        LibDiamond.enforceIsSelf();
        uint256 counter = ++LibLimitOrderStorage.limitOrderStorage().counter;
        emit AllOrderCanceled(address(this), counter);
    }

    function validatePrice(
        uint256 _orderPrice,
        uint256 _orderAmount,
        uint256 _maxFlexibility,
        address[] memory _path
    ) public view {
        uint256[] memory amountsOut = UNISWAP_ROUTER.getAmountsOut(_orderAmount, _path);
        uint256 marketPrice = amountsOut[1];
        if (marketPrice == 0) revert LimitOrderFacet__InvalidMarketPrice();

        uint256 flexibility = (_orderPrice * _maxFlexibility) / basePoint;

        if (
            marketPrice > _orderPrice + flexibility ||
            marketPrice < _orderPrice - flexibility
        ) revert LimitOrderFacet__InvalidPrice();
    }

    function getPrice(
        uint256 _orderPrice,
        uint256 _orderAmount,
        uint256 _maxFlexibility,
        address[] calldata _path
    ) public view returns (uint256 res0, uint256 res1, uint256 flexibility, uint256[] memory amount, bool isTrue) {
        IUniswapV2Pair pair = IUniswapV2Pair(
            UNISWAP_FACTORY.getPair(_path[0], _path[1])
        );
        (res0, res1, ) = pair.getReserves();
        amount = UNISWAP_ROUTER.getAmountsOut(_orderAmount, _path);
        flexibility = (_orderPrice * _maxFlexibility) / basePoint;

        isTrue = (
            amount[1] > _orderPrice + flexibility ||
            amount[1] < _orderPrice - flexibility
        );
    }

    function validateOrder(
        Order calldata order
    ) public view returns (bool isOrderValid) {
        if (order.chainId != block.chainid)
            revert LimitOrderFacet__InvalidChainId();
        if (order.wallet != address(this))
            revert LimitOrderFacet__InvalidWallet();
        if (
            order.startTime > block.timestamp ||
            order.endTime <= block.timestamp
        ) revert LimitOrderFacet__InvalidTimestamp();
        // if (
        //     !_validateSignature(
        //         getTypedDataHash(order, address(this), block.chainid),
        //         order.signature
        //     )
        // ) revert LimitOrderFacet__InvalidSignature();
        if (order.counter != LibLimitOrderStorage.limitOrderStorage().counter)
            revert LimitOrderFacet__InvalidCounter();
        if (order.amount == 0) revert LimitOrderFacet__ZeroAmount();
        if (!validateBalance(order.tokenFrom, order.amount))
            revert LimitOrderFacet__InsufficientBalance();

        isOrderValid = true;
    }

    function validateBalance(
        address _tokenFrom,
        uint256 _amount
    ) public view returns (bool isValid) {
        if (_tokenFrom == address(0))
            isValid = address(this).balance >= _amount;
        else isValid = IERC20(_tokenFrom).balanceOf(address(this)) >= _amount;
    }

    function _validateSignature(
        bytes32 _orderHash,
        bytes memory _signature
    ) internal view returns (bool isSignatureValid) {
        bytes memory validateCall = abi.encodeWithSignature(
            "isValidSignature(bytes32,bytes)",
            _orderHash,
            _signature
        );
        (bool success, bytes memory result) = address(this).staticcall(
            validateCall
        );
        if (!success) {
            revert LimitOrderFacet__ValidateCallFailure();
        }
        bytes4 isValid = bytes4(result);
        isSignatureValid = (isValid == 0x1626ba7e) ? true : false;
    }

    function _sendNativeToken(address _to, uint256 _amount) internal {
        // Call returns a boolean value indicating success or failure.
        // This is the current recommended method to use.
        (bool sent, ) = _to.call{value: _amount}("");
        if (!sent)
            revert LimitOrderFacet__NativeTokenTransferFailure();
    }

    function getDomainSeparator(
        address _contractAddress,
        uint256 _chainId
    ) public pure returns (bytes32) {
        return
            keccak256(
                abi.encode(
                    DOMAIN_TYPEHASH,
                    keccak256("BarzLimitOrder"),
                    keccak256("1"),
                    _chainId,
                    _contractAddress
                )
            );
    }

    function getOrderHash(Order calldata _order) public pure returns (bytes32) {
        return
            keccak256(
                abi.encode(
                    ORDER_TYPEHASH,
                    _order.wallet,
                    _order.tokenFrom,
                    _order.tokenTo,
                    _order.amount,
                    _order.triggerPrice,
                    _order.maxFlexibility,
                    _order.maxSlippage,
                    _order.startTime,
                    _order.endTime,
                    _order.salt,
                    _order.counter,
                    _order.chainId,
                    _order.fee
                )
            );
    }

    function getTypedDataHash(
        Order calldata _order,
        address _contractAddress,
        uint256 _chainId
    ) public pure returns (bytes32) {
        bytes32 domainSeparator = getDomainSeparator(_contractAddress, _chainId);
        bytes32 orderHash = getOrderHash(_order);

        return
            keccak256(abi.encodePacked("\x19\x01", domainSeparator, orderHash));
    }
}



// ============================================================
// FILE: contracts/libraries/LibDiamond.sol
// ============================================================
// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.21;

import {IDiamondCut} from "../facets/base/interfaces/IDiamondCut.sol";
import {IDiamondLoupe} from "../facets/base/interfaces/IDiamondLoupe.sol";

error InitializationFunctionReverted(
    address _initializationContractAddress,
    bytes _calldata
);

library LibDiamond {
    bytes32 constant DIAMOND_STORAGE_POSITION =
        keccak256("trustwallet.barz.diamond.storage");

    struct DiamondStorage {
        // maps function selectors to the facets that execute the functions.
        // and maps the selectors to their position in the selectorSlots array.
        // func selector => address facet, selector position
        mapping(bytes4 => bytes32) facets;
        // array of slots of function selectors.
        // each slot holds 8 function selectors.
        mapping(uint256 => bytes32) selectorSlots;
        // The number of function selectors in selectorSlots
        uint16 selectorCount;
        // Used to query if a contract implements an interface.
        // Used to implement ERC-165.
        mapping(bytes4 => bool) supportedInterfaces;
        // Default Fallback Handler of the barz.
        IDiamondLoupe defaultFallbackHandler;
    }

    function diamondStorage()
        internal
        pure
        returns (DiamondStorage storage ds)
    {
        bytes32 position = DIAMOND_STORAGE_POSITION;
        assembly {
            ds.slot := position
        }
    }

    function enforceIsSelf() internal view {
        require(msg.sender == address(this), "LibDiamond: Caller not self");
    }

    event DiamondCut(
        IDiamondCut.FacetCut[] _diamondCut,
        address _init,
        bytes _calldata
    );

    bytes32 constant CLEAR_ADDRESS_MASK =
        bytes32(uint256(0xffffffffffffffffffffffff));
    bytes32 constant CLEAR_SELECTOR_MASK = bytes32(uint256(0xffffffff << 224));

    // Internal function version of diamondCut
    // This code is almost the same as the external diamondCut,
    // except it is using 'Facet[] memory _diamondCut' instead of
    // 'Facet[] calldata _diamondCut'.
    // The code is duplicated to prevent copying calldata to memory which
    // causes an error for a two dimensional array.
    function diamondCut(
        IDiamondCut.FacetCut[] memory _diamondCut,
        address _init,
        bytes memory _calldata
    ) internal {
        DiamondStorage storage ds = diamondStorage();
        uint256 originalSelectorCount = ds.selectorCount;
        uint256 selectorCount = originalSelectorCount;
        bytes32 selectorSlot;
        // Check if last selector slot is not full
        // "selectorCount & 7" is a gas efficient modulo by eight "selectorCount % 8"
        if (selectorCount & 7 > 0) {
            // get last selectorSlot
            // "selectorSlot >> 3" is a gas efficient division by 8 "selectorSlot / 8"
            selectorSlot = ds.selectorSlots[selectorCount >> 3];
        }
        // loop through diamond cut
        for (uint256 facetIndex; facetIndex < _diamondCut.length; ) {
            (selectorCount, selectorSlot) = addReplaceRemoveFacetSelectors(
                selectorCount,
                selectorSlot,
                _diamondCut[facetIndex].facetAddress,
                _diamondCut[facetIndex].action,
                _diamondCut[facetIndex].functionSelectors
            );

            unchecked {
                facetIndex++;
            }
        }
        if (selectorCount != originalSelectorCount) {
            ds.selectorCount = uint16(selectorCount);
        }
        // If last selector slot is not full
        // "selectorCount & 7" is a gas efficient modulo by eight "selectorCount % 8"
        if (selectorCount & 7 > 0) {
            // "selectorSlot >> 3" is a gas efficient division by 8 "selectorSlot / 8"
            ds.selectorSlots[selectorCount >> 3] = selectorSlot;
        }
        emit DiamondCut(_diamondCut, _init, _calldata);
        initializeDiamondCut(_init, _calldata);
    }

    function addReplaceRemoveFacetSelectors(
        uint256 _selectorCount,
        bytes32 _selectorSlot,
        address _newFacetAddress,
        IDiamondCut.FacetCutAction _action,
        bytes4[] memory _selectors
    ) internal returns (uint256, bytes32) {
        DiamondStorage storage ds = diamondStorage();
        require(
            _selectors.length > 0,
            "LibDiamondCut: No selectors in facet to cut"
        );
        if (_action == IDiamondCut.FacetCutAction.Add) {
            enforceHasContractCode(
                _newFacetAddress,
                "LibDiamondCut: Add facet has no code"
            );
            for (uint256 selectorIndex; selectorIndex < _selectors.length; ) {
                bytes4 selector = _selectors[selectorIndex];
                bytes32 oldFacet = ds.facets[selector];
                require(
                    address(bytes20(oldFacet)) == address(0),
                    "LibDiamondCut: Can't add function that already exists"
                );
                // add facet for selector
                ds.facets[selector] =
                    bytes20(_newFacetAddress) |
                    bytes32(_selectorCount);
                // "_selectorCount & 7" is a gas efficient modulo by eight "_selectorCount % 8"
                // " << 5 is the same as multiplying by 32 ( * 32)
                uint256 selectorInSlotPosition = (_selectorCount & 7) << 5;
                // clear selector position in slot and add selector
                _selectorSlot =
                    (_selectorSlot &
                        ~(CLEAR_SELECTOR_MASK >> selectorInSlotPosition)) |
                    (bytes32(selector) >> selectorInSlotPosition);
                // if slot is full then write it to storage
                if (selectorInSlotPosition == 224) {
                    // "_selectorSlot >> 3" is a gas efficient division by 8 "_selectorSlot / 8"
                    ds.selectorSlots[_selectorCount >> 3] = _selectorSlot;
                    _selectorSlot = 0;
                }
                _selectorCount++;

                unchecked {
                    selectorIndex++;
                }
            }
        } else if (_action == IDiamondCut.FacetCutAction.Replace) {
            enforceHasContractCode(
                _newFacetAddress,
                "LibDiamondCut: Replace facet has no code"
            );
            for (uint256 selectorIndex; selectorIndex < _selectors.length; ) {
                bytes4 selector = _selectors[selectorIndex];
                bytes32 oldFacet = ds.facets[selector];
                address oldFacetAddress = address(bytes20(oldFacet));
                // only useful if immutable functions exist
                require(
                    oldFacetAddress != address(this),
                    "LibDiamondCut: Can't replace immutable function"
                );
                require(
                    oldFacetAddress != _newFacetAddress,
                    "LibDiamondCut: Can't replace function with same function"
                );
                require(
                    oldFacetAddress != address(0),
                    "LibDiamondCut: Can't replace function that doesn't exist"
                );
                // replace old facet address
                ds.facets[selector] =
                    (oldFacet & CLEAR_ADDRESS_MASK) |
                    bytes20(_newFacetAddress);

                unchecked {
                    selectorIndex++;
                }
            }
        } else if (_action == IDiamondCut.FacetCutAction.Remove) {
            require(
                _newFacetAddress == address(0),
                "LibDiamondCut: Remove facet address must be address(0)"
            );
            // "_selectorCount >> 3" is a gas efficient division by 8 "_selectorCount / 8"
            uint256 selectorSlotCount = _selectorCount >> 3;
            // "_selectorCount & 7" is a gas efficient modulo by eight "_selectorCount % 8"
            uint256 selectorInSlotIndex = _selectorCount & 7;
            for (uint256 selectorIndex; selectorIndex < _selectors.length; ) {
                if (_selectorSlot == 0) {
                    // get last selectorSlot
                    selectorSlotCount--;
                    _selectorSlot = ds.selectorSlots[selectorSlotCount];
                    selectorInSlotIndex = 7;
                } else {
                    selectorInSlotIndex--;
                }
                bytes4 lastSelector;
                uint256 oldSelectorsSlotCount;
                uint256 oldSelectorInSlotPosition;
                // adding a block here prevents stack too deep error
                {
                    bytes4 selector = _selectors[selectorIndex];
                    bytes32 oldFacet = ds.facets[selector];
                    require(
                        address(bytes20(oldFacet)) != address(0),
                        "LibDiamondCut: Can't remove function that doesn't exist"
                    );
                    // only useful if immutable functions exist
                    require(
                        address(bytes20(oldFacet)) != address(this),
                        "LibDiamondCut: Can't remove immutable function"
                    );
                    // replace selector with last selector in ds.facets
                    // gets the last selector
                    // " << 5 is the same as multiplying by 32 ( * 32)
                    lastSelector = bytes4(
                        _selectorSlot << (selectorInSlotIndex << 5)
                    );
                    if (lastSelector != selector) {
                        // update last selector slot position info
                        ds.facets[lastSelector] =
                            (oldFacet & CLEAR_ADDRESS_MASK) |
                            bytes20(ds.facets[lastSelector]);
                    }
                    delete ds.facets[selector];
                    uint256 oldSelectorCount = uint16(uint256(oldFacet));
                    // "oldSelectorCount >> 3" is a gas efficient division by 8 "oldSelectorCount / 8"
                    oldSelectorsSlotCount = oldSelectorCount >> 3;
                    // "oldSelectorCount & 7" is a gas efficient modulo by eight "oldSelectorCount % 8"
                    // " << 5 is the same as multiplying by 32 ( * 32)
                    oldSelectorInSlotPosition = (oldSelectorCount & 7) << 5;
                }
                if (oldSelectorsSlotCount != selectorSlotCount) {
                    bytes32 oldSelectorSlot = ds.selectorSlots[
                        oldSelectorsSlotCount
                    ];
                    // clears the selector we are deleting and puts the last selector in its place.
                    oldSelectorSlot =
                        (oldSelectorSlot &
                            ~(CLEAR_SELECTOR_MASK >>
                                oldSelectorInSlotPosition)) |
                        (bytes32(lastSelector) >> oldSelectorInSlotPosition);
                    // update storage with the modified slot
                    ds.selectorSlots[oldSelectorsSlotCount] = oldSelectorSlot;
                } else {
                    // clears the selector we are deleting and puts the last selector in its place.
                    _selectorSlot =
                        (_selectorSlot &
                            ~(CLEAR_SELECTOR_MASK >>
                                oldSelectorInSlotPosition)) |
                        (bytes32(lastSelector) >> oldSelectorInSlotPosition);
                }
                if (selectorInSlotIndex == 0) {
                    delete ds.selectorSlots[selectorSlotCount];
                    _selectorSlot = 0;
                }

                unchecked {
                    selectorIndex++;
                }
            }
            _selectorCount = selectorSlotCount * 8 + selectorInSlotIndex;
        } else {
            revert("LibDiamondCut: Incorrect FacetCutAction");
        }
        return (_selectorCount, _selectorSlot);
    }

    function initializeDiamondCut(
        address _init,
        bytes memory _calldata
    ) internal {
        if (_init == address(0)) {
            return;
        }
        enforceHasContractCode(
            _init,
            "LibDiamondCut: _init address has no code"
        );
        (bool success, bytes memory error) = _init.delegatecall(_calldata);
        if (!success) {
            if (error.length > 0) {
                // bubble up error
                /// @solidity memory-safe-assembly
                assembly {
                    let returndata_size := mload(error)
                    revert(add(32, error), returndata_size)
                }
            } else {
                revert InitializationFunctionReverted(_init, _calldata);
            }
        }
    }

    function enforceHasContractCode(
        address _contract,
        string memory _errorMessage
    ) internal view {
        uint256 contractSize;
        assembly {
            contractSize := extcodesize(_contract)
        }
        require(contractSize > 0, _errorMessage);
    }

    function restrictionsFacet() internal view returns (address facetAddress_) {
        bytes4 selector = bytes4(
            keccak256("verifyRestrictions(address,address,uint256,bytes)")
        );
        facetAddress_ = address(
            bytes20(LibDiamond.diamondStorage().facets[selector])
        );
    }
}



// ============================================================
// FILE: contracts/libraries/LibLimitOrderStorage.sol
// ============================================================
// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.21;

struct LimitOrderStorage {
    uint256 counter;
    mapping(bytes32 => uint8) isInvalid;
}

library LibLimitOrderStorage {
    function limitOrderStorage()
        internal
        pure
        returns (LimitOrderStorage storage ds)
    {
        bytes32 storagePosition = keccak256(
            "v0.trustwallet.diamond.storage.LimitOrderStorage"
        );
        assembly {
            ds.slot := storagePosition
        }
    }
}

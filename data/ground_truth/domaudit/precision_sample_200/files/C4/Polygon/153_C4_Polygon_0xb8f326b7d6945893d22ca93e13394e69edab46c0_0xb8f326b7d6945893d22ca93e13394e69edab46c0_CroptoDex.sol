// SPDX-License-Identifier: UNLICENSED
// Flattened source downloaded from Etherscan
// Address: 0xb8f326b7d6945893d22ca93e13394e69edab46c0
// Contract Name: CroptoDex
// File: @cropto/v2-core/contracts/interfaces/ICroptoV2Factory.sol

pragma solidity >=0.5.0;

interface ICroptoV2Factory {
    event PairCreated(address indexed token0, address indexed token1, address pair, uint256);

    function feeTo() external view returns (address);

    function feeToSetter() external view returns (address);

    function getPair(address tokenA, address tokenB) external view returns (address pair);

    function allPairs(uint256) external view returns (address pair);

    function allPairsLength() external view returns (uint256);

    function createPair(address tokenA, address tokenB) external returns (address pair);

    function setFeeTo(address) external;

    function setFeeToSetter(address) external;
}

// File: @cropto/lib/contracts/libraries/TransferHelper.sol

pragma solidity >=0.6.0;

// helper methods for interacting with ERC20 tokens and sending ETH that do not consistently return true/false
library TransferHelper {
    function safeApprove(address token, address to, uint256 value) internal {
        // bytes4(keccak256(bytes('approve(address,uint256)')));
        (bool success, bytes memory data) = token.call(abi.encodeWithSelector(0x095ea7b3, to, value));
        require(success && (data.length == 0 || abi.decode(data, (bool))), 'TransferHelper: APPROVE_FAILED');
    }

    function safeTransfer(address token, address to, uint256 value) internal {
        (bool success, bytes memory data) = token.call(abi.encodeWithSelector(0xa9059cbb, to, value));
        require(success && (data.length == 0 || abi.decode(data, (bool))), 'TransferHelper: TRANSFER_FAILED');
    }

    function safeTransferFrom(address token, address from, address to, uint256 value) internal {
        (bool success, bytes memory data) = token.call(abi.encodeWithSelector(0x23b872dd, from, to, value));
        require(success && (data.length == 0 || abi.decode(data, (bool))), 'TransferHelper: TRANSFER_FROM_FAILED');
    }

    function safeTransferETH(address to, uint256 value) internal {
        (bool success, ) = to.call{value: value}(new bytes(0));
        require(success, 'TransferHelper: ETH_TRANSFER_FAILED');
    }
}

// File: contracts/interfaces/CroptoV2Router01.sol

pragma solidity >=0.6.2;

interface CroptoV2Router01 {
    function factory() external pure returns (address);

    function WETH() external pure returns (address);

    function addLiquidity(
        address tokenA,
        address tokenB,
        uint256 amountADesired,
        uint256 amountBDesired,
        uint256 amountAMin,
        uint256 amountBMin,
        address to,
        uint256 deadline
    ) external returns (uint256 amountA, uint256 amountB, uint256 liquidity);

    function addLiquidityETH(
        address token,
        uint256 amountTokenDesired,
        uint256 amountTokenMin,
        uint256 amountETHMin,
        address to,
        uint256 deadline
    ) external payable returns (uint256 amountToken, uint256 amountETH, uint256 liquidity);

    function removeLiquidity(
        address tokenA,
        address tokenB,
        uint256 liquidity,
        uint256 amountAMin,
        uint256 amountBMin,
        address to,
        uint256 deadline
    ) external returns (uint256 amountA, uint256 amountB);

    function removeLiquidityETH(
        address token,
        uint256 liquidity,
        uint256 amountTokenMin,
        uint256 amountETHMin,
        address to,
        uint256 deadline
    ) external returns (uint256 amountToken, uint256 amountETH);

    function removeLiquidityWithPermit(
        address tokenA,
        address tokenB,
        uint256 liquidity,
        uint256 amountAMin,
        uint256 amountBMin,
        address to,
        uint256 deadline,
        bool approveMax,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external returns (uint256 amountA, uint256 amountB);

    function removeLiquidityETHWithPermit(
        address token,
        uint256 liquidity,
        uint256 amountTokenMin,
        uint256 amountETHMin,
        address to,
        uint256 deadline,
        bool approveMax,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external returns (uint256 amountToken, uint256 amountETH);

    function swapExactTokensForTokens(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external returns (uint256[] memory amounts);

    function swapTokensForExactTokens(
        uint256 amountOut,
        uint256 amountInMax,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external returns (uint256[] memory amounts);

    function swapExactETHForTokens(
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external payable returns (uint256[] memory amounts);

    function swapTokensForExactETH(
        uint256 amountOut,
        uint256 amountInMax,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external returns (uint256[] memory amounts);

    function swapExactTokensForETH(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external returns (uint256[] memory amounts);

    function swapETHForExactTokens(
        uint256 amountOut,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external payable returns (uint256[] memory amounts);

    function quote(uint256 amountA, uint256 reserveA, uint256 reserveB) external pure returns (uint256 amountB);

    function getAmountOut(
        uint256 amountIn,
        uint256 reserveIn,
        uint256 reserveOut
    ) external view returns (uint256 amountOut);

    function getAmountIn(
        uint256 amountOut,
        uint256 reserveIn,
        uint256 reserveOut
    ) external pure returns (uint256 amountIn);

    function getAmountsOut(uint256 amountIn, address[] calldata path) external view returns (uint256[] memory amounts);

    function getAmountsIn(uint256 amountOut, address[] calldata path) external view returns (uint256[] memory amounts);
}

// File: contracts/interfaces/CroptoV2Router02.sol

pragma solidity >=0.6.2;

interface CroptoV2Router02 is CroptoV2Router01 {
    function removeLiquidityETHSupportingFeeOnTransferTokens(
        address token,
        uint256 liquidity,
        uint256 amountTokenMin,
        uint256 amountETHMin,
        address to,
        uint256 deadline
    ) external returns (uint256 amountETH);

    function removeLiquidityETHWithPermitSupportingFeeOnTransferTokens(
        address token,
        uint256 liquidity,
        uint256 amountTokenMin,
        uint256 amountETHMin,
        address to,
        uint256 deadline,
        bool approveMax,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external returns (uint256 amountETH);

    function swapExactTokensForTokensSupportingFeeOnTransferTokens(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external;

    function swapExactETHForTokensSupportingFeeOnTransferTokens(
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external payable;

    function swapExactTokensForETHSupportingFeeOnTransferTokens(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external;
}

// File: @cropto/v2-core/contracts/interfaces/ICroptoV2Pair.sol

pragma solidity >=0.5.0;

interface ICroptoV2Pair { 
    event Approval(address indexed owner, address indexed spender, uint256 value);
    event Transfer(address indexed from, address indexed to, uint256 value);

    function name() external pure returns (string memory);

    function symbol() external pure returns (string memory);

    function decimals() external pure returns (uint8);

    function totalSupply() external view returns (uint256);

    function balanceOf(address owner) external view returns (uint256);

    function allowance(address owner, address spender) external view returns (uint256);

    function approve(address spender, uint256 value) external returns (bool);

    function transfer(address to, uint256 value) external returns (bool);

    function transferFrom(address from, address to, uint256 value) external returns (bool);

    function DOMAIN_SEPARATOR() external view returns (bytes32);

    function PERMIT_TYPEHASH() external pure returns (bytes32);

    function nonces(address owner) external view returns (uint256);

    function permit(
        address owner,
        address spender,
        uint256 value,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external;

    event Mint(address indexed sender, uint256 amount0, uint256 amount1);
    event Burn(address indexed sender, uint256 amount0, uint256 amount1, address indexed to);
    event Swap(
        address indexed sender,
        uint256 amount0In,
        uint256 amount1In,
        uint256 amount0Out,
        uint256 amount1Out,
        address indexed to
    );
    event Sync(uint112 reserve0, uint112 reserve1);


    function MINIMUM_LIQUIDITY() external pure returns (uint256);

    function factory() external view returns (address);

    function token0() external view returns (address);

    function token1() external view returns (address);

    function getReserves() external view returns (uint112 reserve0, uint112 reserve1, uint32 blockTimestampLast);

    function price0CumulativeLast() external view returns (uint256);

    function price1CumulativeLast() external view returns (uint256);

    function kLast() external view returns (uint256);

    function mint(address to) external returns (uint256 liquidity);

    function burn(address to) external returns (uint256 amount0, uint256 amount1);

    function swap(uint256 amount0Out, uint256 amount1Out, address to, bytes calldata data) external;

    function skim(address to) external;

    function sync() external;

    function initialize(address, address) external;
}

// File: contracts/libraries/SafeMath.sol

pragma solidity =0.6.6;


library SafeMath {
    function add(uint256 x, uint256 y) internal pure returns (uint256 z) {
        require((z = x + y) >= x, 'ds-math-add-overflow');
    }

    function sub(uint256 x, uint256 y) internal pure returns (uint256 z) {
        require((z = x - y) <= x, 'ds-math-sub-underflow');
    }

    function mul(uint256 x, uint256 y) internal pure returns (uint256 z) {
        require(y == 0 || (z = x * y) / y == x, 'ds-math-mul-overflow');
    }
}

// File: contracts/libraries/CroptoV2Library.sol

pragma solidity >=0.5.0;

// File: contracts/libraries/CroptoV2Library.sol

pragma solidity >=0.5.0;

library CroptoV2Library {
    using SafeMath for uint256;

    // returns sorted token addresses, used to handle return values from pairs sorted in this order
    function sortTokens(address tokenA, address tokenB) internal pure returns (address token0, address token1) {
        require(tokenA != tokenB, 'CroptoV2Library: IDENTICAL_ADDRESSES');
        (token0, token1) = tokenA < tokenB ? (tokenA, tokenB) : (tokenB, tokenA);
        require(token0 != address(0), 'CroptoV2Library: ZERO_ADDRESS');
    }

    // calculates the CREATE2 address for a pair without making any external calls
    function pairFor(address factory, address tokenA, address tokenB) internal pure returns (address pair) {
        (address token0, address token1) = sortTokens(tokenA, tokenB);
        pair = address(
            uint256(
                keccak256(
                    abi.encodePacked(
                        hex'ff',
                        factory,
                        keccak256(abi.encodePacked(token0, token1)),
                        hex'fd84b69a18b75b800d244e6e94457adf3f635e7101fdfe61148285465e2e94f2' // init code hash
                    )
                )
            )
        );
    }

    function getReserves(
        address factory,
        address tokenA,
        address tokenB
    ) internal view returns (uint256 reserveA, uint256 reserveB) {
        (address token0, ) = sortTokens(tokenA, tokenB);
        (uint256 reserve0, uint256 reserve1, ) = ICroptoV2Pair(pairFor(factory, tokenA, tokenB)).getReserves();
        (reserveA, reserveB) = tokenA == token0 ? (reserve0, reserve1) : (reserve1, reserve0);
    }

    function quote(uint256 amountA, uint256 reserveA, uint256 reserveB) internal pure returns (uint256 amountB) {
        require(amountA > 0, 'CroptoV2Library: INSUFFICIENT_AMOUNT');
        require(reserveA > 0 && reserveB > 0, 'CroptoV2Library: INSUFFICIENT_LIQUIDITY');
        amountB = amountA.mul(reserveB) / reserveA;
    }
    
    // Use external commission rate parameter instead of hardcoded value
    function getAmountOut(
        uint256 amountIn,
        uint256 reserveIn,
        uint256 reserveOut,
        uint256 commissionRate
    ) internal pure returns (uint256 amountOut, uint256 commission) {
        require(amountIn > 0, 'CroptoV2Library: INSUFFICIENT_INPUT_AMOUNT');
        require(reserveIn > 0 && reserveOut > 0, 'CroptoV2Library: INSUFFICIENT_LIQUIDITY');
        
        uint256 fee = (amountIn * commissionRate) / 1000; 
        
        uint256 amountInWithFee = (amountIn - fee) * 997;
        
        uint256 numerator = amountInWithFee * reserveOut;
        uint256 denominator = (reserveIn * 1000) + amountInWithFee;
        amountOut = numerator / denominator;

        commission = fee;
    }

    function getAmountIn(
        uint256 amountOut,
        uint256 reserveIn,
        uint256 reserveOut
    ) internal pure returns (uint256 amountIn) {
        require(amountOut > 0, 'CroptoV2Library: INSUFFICIENT_OUTPUT_AMOUNT');
        require(reserveIn > 0 && reserveOut > 0, 'CroptoV2Library: INSUFFICIENT_LIQUIDITY');
        uint256 numerator = reserveIn.mul(amountOut).mul(1000);
        uint256 denominator = reserveOut.sub(amountOut).mul(997);
        amountIn = (numerator / denominator).add(1);
    }

    // Added commissionRate parameter
    function getAmountsOut(
    address factory,
    uint256 amountIn,
    address[] memory path,
    uint256 commissionRate
    ) internal view returns (uint256[] memory amounts, uint256 totalCommission) {
        require(path.length >= 2, 'CroptoV2Library: INVALID_PATH');
        
        amounts = new uint256[](path.length);
        amounts[0] = amountIn;
        totalCommission = 0;

        for (uint256 i = 0; i < path.length - 1; i++) {
            (uint256 reserveIn, uint256 reserveOut) = getReserves(factory, path[i], path[i + 1]);
            (uint256 amountOut, uint256 commission) = getAmountOut(amounts[i], reserveIn, reserveOut, commissionRate);
            amounts[i + 1] = amountOut;
            totalCommission = totalCommission.add(commission); // Accumulate commission
        }
    }

    function getAmountsIn(
        address factory,
        uint256 amountOut,
        address[] memory path
    ) internal view returns (uint256[] memory amounts) {
        require(path.length >= 2, 'CroptoV2Library: INVALID_PATH');
        amounts = new uint256[](path.length);
        amounts[amounts.length - 1] = amountOut;
        for (uint256 i = path.length - 1; i > 0; i--) {
            (uint256 reserveIn, uint256 reserveOut) = getReserves(factory, path[i - 1], path[i]);
            amounts[i - 1] = getAmountIn(amounts[i], reserveIn, reserveOut);
        }
    }
}


// File: contracts/interfaces/IERC20.sol

pragma solidity >=0.5.0;

interface IERC20 {
    event Approval(address indexed owner, address indexed spender, uint256 value);
    event Transfer(address indexed from, address indexed to, uint256 value);

    function name() external view returns (string memory);

    function symbol() external view returns (string memory);

    function decimals() external view returns (uint8);

    function totalSupply() external view returns (uint256);

    function balanceOf(address owner) external view returns (uint256);

    function allowance(address owner, address spender) external view returns (uint256);

    function approve(address spender, uint256 value) external returns (bool);

    function transfer(address to, uint256 value) external returns (bool);

    function transferFrom(address from, address to, uint256 value) external returns (bool);
}

// File: contracts/interfaces/IWETH.sol

pragma solidity >=0.5.0;

interface IWETH {
    function deposit() external payable;

    function transfer(address to, uint256 value) external returns (bool);

    function withdraw(uint256) external;
}

contract Context {
    function _msgSender() internal view returns (address) {
        return msg.sender;
    }

    function _msgData() internal pure  returns (bytes memory) {
        return msg.data;
    }

    function _contextSuffixLength() internal pure returns (uint256) {
        return 0;
    }
}

contract Ownable is Context {
    address private _owner;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    /**
     * @dev Initializes the contract setting the address provided by the deployer as the initial owner.
     */
    constructor(address initialOwner) public {
        require(initialOwner != address(0), 'Address not null');
        _transferOwnership(initialOwner);
    }

    /**
     * @dev Throws if called by any account other than the owner.
     */
    modifier onlyOwner() {
        _checkOwner();
        _;
    }

    /**
     * @dev Returns the address of the current owner.
     */
    function owner() public view returns (address) {
        return _owner;
    }

    /**
     * @dev Throws if the sender is not the owner.
     */
    function _checkOwner() internal view {
        require(owner() == _msgSender(), 'Not owner');
    }

    /**
     * @dev Leaves the contract without owner. It will not be possible to call
     * `onlyOwner` functions. Can only be called by the current owner.
     *
     * NOTE: Renouncing ownership will leave the contract without an owner,
     * thereby disabling any functionality that is only available to the owner.
     */
    function renounceOwnership() public onlyOwner {
        _transferOwnership(address(0));
    }

    /**
     * @dev Transfers ownership of the contract to a new account (`newOwner`).
     * Can only be called by the current owner.
     */
    function transferOwnership(address newOwner) public onlyOwner {
        require(newOwner != address(0), 'Not owner');
        _transferOwnership(newOwner);
    }

    /**
     * @dev Transfers ownership of the contract to a new account (`newOwner`).
     * Internal function without access restriction.
     */
    function _transferOwnership(address newOwner) internal {
        address oldOwner = _owner;
        _owner = newOwner;
        emit OwnershipTransferred(oldOwner, newOwner);
    }
}

// File: contracts/cropto.sol

pragma solidity =0.6.6;
pragma experimental ABIEncoderV2;

contract CroptoDex is CroptoV2Router02, Ownable {
    using SafeMath for uint256;

    address public immutable override factory;
    address public immutable override WETH;
    mapping(address => bool) public whiteLists;
    mapping(address => uint256) public whitelistTimestamps; 
    mapping(address => bytes32) public whitelistTxHashes; // Transaction hash mapping
    address[] public activeWhitelists; // Array of active addresses
    address[] public inactiveWhitelists; // Array of inactive addresses
    mapping(address => bool) public pairStatus ; //25.03.2025 pair status is added
    
    uint256 public commissionRate = 3;

    uint256 public commissionRateSwapExactTokensForTokens = 3;

    uint256 public commissionRateSwapTokensForExactTokens = 3;

    uint256 public commissionRateSwapExactTokensForTokensSupportingFeeOnTransferTokens = 3;
    
    
    PairInfo[] public allPairs;
    mapping(address => address) public pairCreator;
    TransactionData[] public transactions;
    
    event TransactionRecorded(
        uint256 comissionValue,
        address indexed createAddress,
        uint256 timestamp,
        address poolAddress,
        address tokenOne,
        address tokenTwo
        // bytes32 transactionHash
    );

    //3.04.2025
    event AdminStatusChanged(address indexed admin, bool status, uint256 timestamp,bytes32 txHash);
    event CommissionRateChanged(uint256 oldRate, uint256 newRate, uint256 timestamp);

    event CommissionRateChangedSWapExactToken(uint256 oldRate, uint256 newRate, uint256 timestamp);

    struct PairInfo { //25.03.2025 PairInfo is added 
    address pairAddress;
    bool status;
    uint256 timeStamp;
    uint256 firstInAmount;
    uint256 firstOutAmount;
    }

    struct TransactionData {
        uint256 commissionValue;
        address createAddress;
        uint256 timestamp;
        address poolAddress;
        address tokenOne;
        address tokenTwo;
        // bytes32 transactionHash; //2.04.2025 tarihinde komisyon sayfasına polygonscan linki koymak için eklendi
    }

    struct PoolData {
        address creator;
        address pool;
        uint256 amount0;
        uint256 amount1;
        address token0;
        address token1;
        bool status;
        uint256 timeStamp;
        uint256 firstInAmount;
        uint256 firstOutAmount;
    }

    modifier ensure(uint256 deadline) {
        require(deadline >= block.timestamp, 'CroptoDexV2Router: EXPIRED');
        _;
    }

    constructor(address _factory, address _WETH) public Ownable(msg.sender) {
        factory = _factory;
        WETH = _WETH;
    }

    receive() external payable {
        assert(msg.sender == WETH); 
    }

    modifier onlyWhiteLister() {
        require(whiteLists[msg.sender], 'Not whitelister');
        _;
    }
        // Add function to update commission rate
    function setCommissionRate(uint256 _commissionRate) external onlyOwner {
        // require(_commissionRate <= 50, "CroptoDexV2Router: COMMISSION_RATE_TOO_HIGH"); // Max 5%
        uint256 oldRate = commissionRate;
        commissionRate = _commissionRate;
        emit CommissionRateChanged(oldRate, _commissionRate, block.timestamp);
    }

        // Get current commission rate
    function getCommissionRate() external view returns (uint256) {
        return commissionRate;
    }



    function setCommissionRateSwapExactTokensForTokens(uint256 _commissionRateSwapExactTokensForTokens) external onlyOwner {
        // require(_commissionRate <= 50, "CroptoDexV2Router: COMMISSION_RATE_TOO_HIGH"); // Max 5%
        uint256 oldRate = commissionRateSwapExactTokensForTokens;
        commissionRateSwapExactTokensForTokens = _commissionRateSwapExactTokensForTokens;
        emit CommissionRateChangedSWapExactToken(oldRate, _commissionRateSwapExactTokensForTokens, block.timestamp);
    }

        // Get current commission rate
    function getCommissionRateSwapExactTokensForTokens() external view returns (uint256) {
        return commissionRateSwapExactTokensForTokens;
    }


    function setCommissionRateSwapTokensForExactTokens(uint256 _commissionRateSwapTokensForExactTokens) external onlyOwner {
        // require(_commissionRate <= 50, "CroptoDexV2Router: COMMISSION_RATE_TOO_HIGH"); // Max 5%
        uint256 oldRate = commissionRateSwapTokensForExactTokens;
        commissionRateSwapTokensForExactTokens = _commissionRateSwapTokensForExactTokens;
        emit CommissionRateChangedSWapExactToken(oldRate, _commissionRateSwapTokensForExactTokens, block.timestamp);
    }

        // Get current commission rate
    function getCommissionRateSwapTokensForExactTokens() external view returns (uint256) {
        return commissionRateSwapTokensForExactTokens;
    }




    function setCommissionRateSwapExactTokensForTokensSupportingFeeOnTransferTokens(uint256 _commissionRateSwapExactTokensForTokensSupportingFeeOnTransferTokens) external onlyOwner {
        // require(_commissionRate <= 50, "CroptoDexV2Router: COMMISSION_RATE_TOO_HIGH"); // Max 5%
        uint256 oldRate = commissionRateSwapExactTokensForTokensSupportingFeeOnTransferTokens;
        commissionRateSwapExactTokensForTokensSupportingFeeOnTransferTokens = _commissionRateSwapExactTokensForTokensSupportingFeeOnTransferTokens;
        emit CommissionRateChangedSWapExactToken(oldRate, _commissionRateSwapExactTokensForTokensSupportingFeeOnTransferTokens, block.timestamp);
    }

        // Get current commission rate
    function getCommissionRateSwapExactTokensForTokensSupportingFeeOnTransferTokens() external view returns (uint256) {
        return commissionRateSwapExactTokensForTokensSupportingFeeOnTransferTokens;
    }



    function setWhiteList(address user, bool status) public onlyOwner returns (bytes32 txHash) {
        uint256 timestamp = block.timestamp;
        // bool isActive = whiteLists[user];
        bool existsInActive = _isInArray(user, true);
        bool existsInInactive = _isInArray(user, false);

        whiteLists[user] = status;
        whitelistTimestamps[user] = timestamp;

        if (status == true) {
            if (!existsInActive) {
                activeWhitelists.push(user);
            }
            if (existsInInactive) {
                _removeFromArray(user, false);
            }
        } else {
            if (existsInActive) {
                _removeFromArray(user, true);
            }
            if (!existsInInactive) {
                inactiveWhitelists.push(user);
            }
        }

        // Generate transaction hash
        // txHash = keccak256(abi.encodePacked(blockhash(block.number - 1), msg.sender, user, status, timestamp));
        whitelistTxHashes[user] = txHash;

        emit AdminStatusChanged(user, status, timestamp,txHash);
        return txHash;
    }


    //helper method to check if address is in whitelistAddresses array
    function _isInArray(address user, bool checkActiveArray) internal view returns (bool) {
        address[] storage arrayToCheck = checkActiveArray ? activeWhitelists : inactiveWhitelists;
        
        for (uint256 i = 0; i < arrayToCheck.length; i++) {
            if (arrayToCheck[i] == user) {
                return true;
            }
        }
        return false;
    }

    function _removeFromArray(address user, bool fromActiveArray) internal {
        address[] storage arrayToModify = fromActiveArray ? activeWhitelists : inactiveWhitelists;
        
        for (uint256 i = 0; i < arrayToModify.length; i++) {
            if (arrayToModify[i] == user) {
                // Move the last element to this position and pop
                arrayToModify[i] = arrayToModify[arrayToModify.length - 1];
                arrayToModify.pop();
                break;
            }
        }
    }

    function getPools()
        public
        view
        returns (
            address[] memory creators,
            address[] memory pools,
            address[] memory token0s,
            address[] memory token1s,
            uint256[] memory amount0s,
            uint256[] memory amount1s,
            bool[] memory statuses,
            uint256[] memory timestamps,
            uint256[] memory firstInAmounts,
            uint256[] memory firstOutAmounts
        )
    {
        uint256 length = allPairs.length;

        creators = new address[](length);
        pools = new address[](length);
        token0s = new address[](length);
        token1s = new address[](length);
        amount0s = new uint256[](length);
        amount1s = new uint256[](length);
        statuses = new bool[](length);
        timestamps = new uint256[](length);
        firstInAmounts = new uint256[](length);
        firstOutAmounts = new uint256[](length);

        for (uint256 i = 0; i < length; i++) {
            address pair = allPairs[i].pairAddress;

            creators[i] = pairCreator[pair];
            pools[i] = pair;

            token0s[i] = ICroptoV2Pair(pair).token0();
            token1s[i] = ICroptoV2Pair(pair).token1();

            amount0s[i] = IERC20(token0s[i]).balanceOf(pair);
            amount1s[i] = IERC20(token1s[i]).balanceOf(pair);

            statuses[i] = allPairs[i].status;
            timestamps[i] = allPairs[i].timeStamp;
            firstInAmounts[i] = allPairs[i].firstInAmount;
            firstOutAmounts[i] = allPairs[i].firstOutAmount;
        }
    }

    
// Get all whitelists (both active and inactive) with transaction hashes
    function getWhitelists() public view returns(
        address[] memory addresses, 
        bool[] memory statuses, 
        uint256[] memory timestamps,
        bytes32[] memory txHashes
    ) {
        uint256 totalLength = activeWhitelists.length + inactiveWhitelists.length;
        
        addresses = new address[](totalLength);
        statuses = new bool[](totalLength);
        timestamps = new uint256[](totalLength);
        txHashes = new bytes32[](totalLength);
        
        // First add all active addresses
        for (uint256 i = 0; i < activeWhitelists.length; i++) {
            addresses[i] = activeWhitelists[i];
            statuses[i] = true;
            timestamps[i] = whitelistTimestamps[activeWhitelists[i]];
            txHashes[i] = whitelistTxHashes[activeWhitelists[i]];
        }
        
        // Then add all inactive addresses
        uint256 offset = activeWhitelists.length;
        for (uint256 i = 0; i < inactiveWhitelists.length; i++) {
            addresses[offset + i] = inactiveWhitelists[i];
            statuses[offset + i] = false;
            timestamps[offset + i] = whitelistTimestamps[inactiveWhitelists[i]];
            txHashes[offset + i] = whitelistTxHashes[inactiveWhitelists[i]];
        }
        
        return (addresses, statuses, timestamps, txHashes);
    }
    // Get only active whitelisted addresses
    function getActiveWhitelists() public view returns(address[] memory) {
        return activeWhitelists;
    }

    // Get only inactive whitelisted addresses
    function getInactiveWhitelists() public view returns(address[] memory) {
        return inactiveWhitelists;
    }



    // function getWhitelists() public view returns(address[] memory) {
    //     return whitelistAddresses;
    // }
 
    // **** ADD LIQUIDITY ****
    function _addLiquidity(
        address tokenA,
        address tokenB,
        uint256 amountADesired,
        uint256 amountBDesired,
        uint256 amountAMin,
        uint256 amountBMin
    ) internal virtual returns (uint256 amountA, uint256 amountB) {
        if (ICroptoV2Factory(factory).getPair(tokenA, tokenB) == address(0)) {
            address pair = ICroptoV2Factory(factory).createPair(tokenA, tokenB);
            allPairs.push(PairInfo({ // 25.03.2025, add data to allPairs array to keep track of it
                pairAddress: pair,
                status: true,
                timeStamp: block.timestamp,
                firstInAmount:amountADesired,
                firstOutAmount:amountBDesired
            }));
            pairStatus[pair] = true; //25.03.2025 update pair status 
            pairCreator[pair] = _msgSender();
        }
        (uint256 reserveA, uint256 reserveB) = CroptoV2Library.getReserves(factory, tokenA, tokenB);
        if (reserveA == 0 && reserveB == 0) {
            (amountA, amountB) = (amountADesired, amountBDesired);
        } else {
            uint256 amountBOptimal = CroptoV2Library.quote(amountADesired, reserveA, reserveB);
            if (amountBOptimal <= amountBDesired) {
                require(amountBOptimal >= amountBMin, 'CroptoDexV2Router: INSUFFICIENT_B_AMOUNT');
                (amountA, amountB) = (amountADesired, amountBOptimal);
            } else {
                uint256 amountAOptimal = CroptoV2Library.quote(amountBDesired, reserveB, reserveA);
                assert(amountAOptimal <= amountADesired);
                require(amountAOptimal >= amountAMin, 'CroptoDexV2Router: INSUFFICIENT_A_AMOUNT');
                (amountA, amountB) = (amountAOptimal, amountBDesired);
            }
        }
    }

    function addLiquidity(
        address tokenA,
        address tokenB,
        uint256 amountADesired,
        uint256 amountBDesired,
        uint256 amountAMin,
        uint256 amountBMin,
        address to,
        uint256 deadline
    )
    external
        virtual
        override
        onlyWhiteLister
        ensure(deadline)
        returns (uint256 amountA, uint256 amountB, uint256 liquidity)
        {
            (amountA, amountB) = _addLiquidity(tokenA, tokenB, amountADesired, amountBDesired, amountAMin, amountBMin);
            address pair = CroptoV2Library.pairFor(factory, tokenA, tokenB);
            TransferHelper.safeTransferFrom(tokenA, msg.sender, pair, amountA);
            TransferHelper.safeTransferFrom(tokenB, msg.sender, pair, amountB);
            liquidity = ICroptoV2Pair(pair).mint(to);
        }

    function addLiquidityETH(
        address token,
        uint256 amountTokenDesired,
        uint256 amountTokenMin,
        uint256 amountETHMin,
        address to,
        uint256 deadline
    )
        external
        payable
        virtual
        override
        onlyWhiteLister
        ensure(deadline)
        returns (uint256 amountToken, uint256 amountETH, uint256 liquidity)
    {
        (amountToken, amountETH) = _addLiquidity(
            token,
            WETH,
            amountTokenDesired,
            msg.value,
            amountTokenMin,
            amountETHMin
        );
        address pair = CroptoV2Library.pairFor(factory, token, WETH);
        TransferHelper.safeTransferFrom(token, msg.sender, pair, amountToken);
        IWETH(WETH).deposit{value: amountETH}();
        assert(IWETH(WETH).transfer(pair, amountETH));
        liquidity = ICroptoV2Pair(pair).mint(to);
        if (msg.value > amountETH) TransferHelper.safeTransferETH(msg.sender, msg.value - amountETH);
        
    }

    // **** REMOVE LIQUIDITY ****
    function removeLiquidity(
        address tokenA,
        address tokenB,
        uint256 liquidity,
        uint256 amountAMin,
        uint256 amountBMin,
        address to,
        uint256 deadline
    ) public virtual override onlyWhiteLister ensure(deadline) returns (uint256 amountA, uint256 amountB) {
        address pair = CroptoV2Library.pairFor(factory, tokenA, tokenB);
        ICroptoV2Pair(pair).transferFrom(msg.sender, pair, liquidity); // send liquidity to pair
        (uint256 amount0, uint256 amount1) = ICroptoV2Pair(pair).burn(to);
        (address token0, ) = CroptoV2Library.sortTokens(tokenA, tokenB);
        (amountA, amountB) = tokenA == token0 ? (amount0, amount1) : (amount1, amount0);
        require(amountA >= amountAMin, 'CroptoDexV2Router: INSUFFICIENT_A_AMOUNT');
        require(amountB >= amountBMin, 'CroptoDexV2Router: INSUFFICIENT_B_AMOUNT');
    }

    function removeLiquidityETH(
        address token,
        uint256 liquidity,
        uint256 amountTokenMin,
        uint256 amountETHMin,
        address to,
        uint256 deadline
    ) public virtual override onlyWhiteLister ensure(deadline) returns (uint256 amountToken, uint256 amountETH) {
        (amountToken, amountETH) = removeLiquidity(
            token,
            WETH,
            liquidity,
            amountTokenMin,
            amountETHMin,
            address(this),
            deadline
        );
        TransferHelper.safeTransfer(token, to, amountToken);
        IWETH(WETH).withdraw(amountETH);
        TransferHelper.safeTransferETH(to, amountETH);
    }

    function removeLiquidityWithPermit(
        address tokenA,
        address tokenB,
        uint256 liquidity,
        uint256 amountAMin,
        uint256 amountBMin,
        address to,
        uint256 deadline,
        bool approveMax,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external virtual override onlyWhiteLister returns (uint256 amountA, uint256 amountB) {
        address pair = CroptoV2Library.pairFor(factory, tokenA, tokenB);
        uint256 value = approveMax ? uint256(-1) : liquidity;
        ICroptoV2Pair(pair).permit(msg.sender, address(this), value, deadline, v, r, s);
        (amountA, amountB) = removeLiquidity(tokenA, tokenB, liquidity, amountAMin, amountBMin, to, deadline);
    }

    function removeLiquidityETHWithPermit(
        address token,
        uint256 liquidity,
        uint256 amountTokenMin,
        uint256 amountETHMin,
        address to,
        uint256 deadline,
        bool approveMax,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external virtual override onlyWhiteLister returns (uint256 amountToken, uint256 amountETH) {
        address pair = CroptoV2Library.pairFor(factory, token, WETH);
        uint256 value = approveMax ? uint256(-1) : liquidity;
        ICroptoV2Pair(pair).permit(msg.sender, address(this), value, deadline, v, r, s);
        (amountToken, amountETH) = removeLiquidityETH(token, liquidity, amountTokenMin, amountETHMin, to, deadline);
    }

    // **** REMOVE LIQUIDITY (supporting fee-on-transfer tokens) ****
    function removeLiquidityETHSupportingFeeOnTransferTokens(
        address token,
        uint256 liquidity,
        uint256 amountTokenMin,
        uint256 amountETHMin,
        address to,
        uint256 deadline
    ) public virtual override ensure(deadline) returns (uint256 amountETH) {
        (, amountETH) = removeLiquidity(token, WETH, liquidity, amountTokenMin, amountETHMin, address(this), deadline);
        TransferHelper.safeTransfer(token, to, IERC20(token).balanceOf(address(this)));
        IWETH(WETH).withdraw(amountETH);
        TransferHelper.safeTransferETH(to, amountETH);
    }

    function removeLiquidityETHWithPermitSupportingFeeOnTransferTokens(
        address token,
        uint256 liquidity,
        uint256 amountTokenMin,
        uint256 amountETHMin,
        address to,
        uint256 deadline,
        bool approveMax,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external virtual override returns (uint256 amountETH) {
        address pair = CroptoV2Library.pairFor(factory, token, WETH);
        uint256 value = approveMax ? uint256(-1) : liquidity;
        ICroptoV2Pair(pair).permit(msg.sender, address(this), value, deadline, v, r, s);
        amountETH = removeLiquidityETHSupportingFeeOnTransferTokens(
            token,
            liquidity,
            amountTokenMin,
            amountETHMin,
            to,
            deadline
        );
    }

    // **** SWAP ****
    function _swap(uint256[] memory amounts, address[] memory path, address _to) internal virtual {
        for (uint256 i; i < path.length - 1; i++) {
            (address input, address output) = (path[i], path[i + 1]);
            (address token0, ) = CroptoV2Library.sortTokens(input, output);
            uint256 amountOut = amounts[i + 1];
            (uint256 amount0Out, uint256 amount1Out) = input == token0
                ? (uint256(0), amountOut)
                : (amountOut, uint256(0));
            address to = i < path.length - 2 ? CroptoV2Library.pairFor(factory, output, path[i + 2]) : _to;
            ICroptoV2Pair(CroptoV2Library.pairFor(factory, input, output)).swap(
                amount0Out,
                amount1Out,
                to,
                new bytes(0)
            );
        }
    }

    // function swapExactTokensForTokens(
    //     uint256 amountIn,
    //     uint256 amountOutMin,
    //     address[] calldata path,
    //     address to,
    //     uint256 deadline
    // ) external virtual override ensure(deadline) returns (uint256[] memory amounts) {
    //     address pairAddress = CroptoV2Library.pairFor(factory, path[0], path[1]);
    //     require(pairStatus[pairAddress], "CroptoDexV2Router: PAIR_INACTIVE"); 

    //     uint256 commissionRateSwapExactTokensForTokens;

    //     // Use the dynamic commission rate
    //     (amounts, commissionRateSwapExactTokensForTokens) = CroptoV2Library.getAmountsOut(factory, amountIn, path, commissionRate);
    //     require(amounts[amounts.length - 1] >= amountOutMin, 'CroptoDexV2Router: INSUFFICIENT_OUTPUT_AMOUNT');
        

    //     address feeRecipient = ICroptoV2Factory(factory).feeToSetter();
    //     require(feeRecipient != address(0), "CroptoDexV2Router: INVALID_FEE_RECIPIENT");
    //     TransferHelper.safeTransferFrom(
    //         path[0],
    //         msg.sender,
    //         feeRecipient,
    //         commissionRateSwapExactTokensForTokens
    //     );

    //     TransferHelper.safeTransferFrom(
    //         path[0],
    //         msg.sender,
    //         CroptoV2Library.pairFor(factory, path[0], path[1]),
    //         amounts[0]
    //     );

    //     transactions.push(TransactionData({
    //         commissionValue: commissionRateSwapExactTokensForTokens,
    //         createAddress: msg.sender,
    //         timestamp: block.timestamp,
    //         tokenOne: path[0],
    //         tokenTwo: path[1],
    //         poolAddress: pairAddress
    //     }));
    //     emit TransactionRecorded(
    //         commissionAmount,
    //         msg.sender,
    //         block.timestamp,
    //         pairAddress,
    //         path[0],
    //         path[1]
    //     );
        
    //     _swap(amounts, path, to);
    // }
    function swapExactTokensForTokens(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external virtual override ensure(deadline) returns (uint256[] memory amounts) {
        address pairAddress = CroptoV2Library.pairFor(factory, path[0], path[1]);
        require(pairStatus[pairAddress], "CroptoDexV2Router: PAIR_INACTIVE");

        // Use dynamic commission logic from library
        uint256 commissionAmount;
        (amounts, commissionAmount) = CroptoV2Library.getAmountsOut(factory, amountIn, path, commissionRateSwapExactTokensForTokens);
        
        require(amounts[amounts.length - 1] >= amountOutMin, "CroptoDexV2Router: INSUFFICIENT_OUTPUT_AMOUNT");

        address feeRecipient = ICroptoV2Factory(factory).feeToSetter();
        require(feeRecipient != address(0), "CroptoDexV2Router: INVALID_FEE_RECIPIENT");

        // Send commission to fee recipient
        TransferHelper.safeTransferFrom(
            path[0],
            msg.sender,
            feeRecipient,
            commissionAmount
        );

        // Send net amount to the pair contract
        TransferHelper.safeTransferFrom(
            path[0],
            msg.sender,
            pairAddress,
            amounts[0]
        );

        transactions.push(TransactionData({
            commissionValue: commissionAmount,
            createAddress: msg.sender,
            timestamp: block.timestamp,
            tokenOne: path[0],
            tokenTwo: path[1],
            poolAddress: pairAddress
        }));

        emit TransactionRecorded(
            commissionAmount,
            msg.sender,
            block.timestamp,
            pairAddress,
            path[0],
            path[1]
        );

        _swap(amounts, path, to);
    }


    function swapTokensForExactTokens(
        uint256 amountOut,
        uint256 amountInMax,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external virtual override ensure(deadline) returns (uint256[] memory amounts) {
        address pairAddress = CroptoV2Library.pairFor(factory, path[0], path[1]);
        require(pairStatus[pairAddress], "CroptoDexV2Router: PAIR_INACTIVE");

        // Calculate commission from within amountInMax
        uint256 commissionAmount = (amountInMax * commissionRateSwapTokensForExactTokens) / (10000 + commissionRateSwapTokensForExactTokens);
        uint256 swapAmount = amountInMax - commissionAmount;

        // Calculate how much tokens are needed for the given output
        amounts = CroptoV2Library.getAmountsIn(factory, amountOut, path);
        require(swapAmount >= amounts[0], "CroptoDexV2Router: INSUFFICIENT_INPUT_AFTER_COMMISSION");

        // Record transaction
        transactions.push(TransactionData({
            commissionValue: commissionAmount,
            createAddress: msg.sender,
            timestamp: block.timestamp,
            tokenOne: path[0],
            tokenTwo: path[1],
            poolAddress: pairAddress
        }));

        emit TransactionRecorded(
            commissionAmount,
            msg.sender,
            block.timestamp,
            pairAddress,
            path[0],
            path[1]
        );

        // Send commission to fee recipient
        address feeRecipient = ICroptoV2Factory(factory).feeToSetter();
        require(feeRecipient != address(0), "CroptoDexV2Router: INVALID_FEE_RECIPIENT");

        TransferHelper.safeTransferFrom(
            path[0],
            msg.sender,
            feeRecipient,
            commissionAmount
        );

        // Send actual swap amount to the pair
        TransferHelper.safeTransferFrom(
            path[0],
            msg.sender,
            pairAddress,
            amounts[0]
        );

        // Perform swap
        _swap(amounts, path, to);
    }

    // 25.03.2025 added commission
    function swapExactETHForTokens(
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external payable virtual override ensure(deadline) returns (uint256[] memory amounts) {
        require(path[0] == WETH, 'CroptoDexV2Router: INVALID_PATH');
        uint256 commissionAmount;
        (amounts, commissionAmount) = CroptoV2Library.getAmountsOut(factory, msg.value, path, commissionRate);
        require(amounts[amounts.length - 1] >= amountOutMin, 'CroptoDexV2Router: INSUFFICIENT_OUTPUT_AMOUNT');

        address pairAddress = CroptoV2Library.pairFor(factory, path[1], WETH);
        require(pairStatus[pairAddress], "CroptoDexV2Router: PAIR_INACTIVE");
        //added this swap to tx array in order to keep track and show it in admin page. 25.03.2025 
        address feeRecipient = ICroptoV2Factory(factory).feeToSetter();
        require(feeRecipient != address(0), "CroptoDexV2Router: INVALID_FEE_RECIPIENT");
        TransferHelper.safeTransferFrom(
            path[0],
            msg.sender,
            feeRecipient,
            commissionAmount
        );

        transactions.push(TransactionData({
            commissionValue: commissionAmount,
            createAddress: msg.sender,
            timestamp: block.timestamp,
            tokenOne:path[0],
            tokenTwo:path[1],
            poolAddress:pairAddress
        }));
        emit TransactionRecorded(
            commissionAmount,
            msg.sender,
            block.timestamp,
            pairAddress,
            path[0],
            path[1]
        );


        IWETH(WETH).deposit{value: amounts[0]}();
        assert(IWETH(WETH).transfer(CroptoV2Library.pairFor(factory, path[0], path[1]), amounts[0]));
        _swap(amounts, path, to);
    }
    
    function swapTokensForExactETH(
        uint256 amountOut,
        uint256 amountInMax,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external virtual override ensure(deadline) returns (uint256[] memory amounts) {
        require(path[path.length - 1] == WETH, 'CroptoDexV2Router: INVALID_PATH');

        address pairAddress = CroptoV2Library.pairFor(factory, path[0], path[1]);
        amounts = CroptoV2Library.getAmountsIn(factory, amountOut, path);
        // require(amounts[0] <= amountInMax, 'CroptoDexV2Router: EXCESSIVE_INPUT_AMOUNT');

        uint256 commissionAmount;
        (amounts, commissionAmount) = CroptoV2Library.getAmountsOut(factory, amountOut, path, commissionRate);

        transactions.push(TransactionData({
            commissionValue: commissionAmount,
            createAddress: msg.sender,
            timestamp: block.timestamp,
            tokenOne: path[0],
            tokenTwo: path[1],
            poolAddress: pairAddress
            // transactionHash: typeHash
        }));
        emit TransactionRecorded(
            commissionAmount,
            msg.sender,
            block.timestamp,
            pairAddress,
            path[0],
            path[1]
            // typeHash
        );
        
        address feeRecipient = ICroptoV2Factory(factory).feeToSetter();
        require(feeRecipient != address(0), "CroptoDexV2Router: INVALID_FEE_RECIPIENT");
        TransferHelper.safeTransferFrom(
            path[0],
            msg.sender,
            feeRecipient,
            commissionAmount
        );


        TransferHelper.safeTransferFrom(
            path[0],
            msg.sender,
            pairAddress,
            amounts[0]
        );
        _swap(amounts, path, address(this));
        IWETH(WETH).withdraw(amounts[amounts.length - 1]);
        TransferHelper.safeTransferETH(to, amounts[amounts.length - 1]);
    }

    function swapExactTokensForETH(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external virtual override ensure(deadline) returns (uint256[] memory amounts) {
        // Input validation
        require(path.length >= 2, "CroptoDexV2Router: INVALID_PATH_LENGTH");
        require(path[path.length - 1] == WETH, "CroptoDexV2Router: INVALID_PATH");
        require(amountIn > 0, "CroptoDexV2Router: INSUFFICIENT_INPUT_AMOUNT");
        require(to != address(0), "CroptoDexV2Router: INVALID_RECIPIENT");

        // Check if pair is active
        address pairAddress = CroptoV2Library.pairFor(factory, path[0], path[1]);
        require(pairStatus[pairAddress], "CroptoDexV2Router: PAIR_INACTIVE");

        // Get fee recipient and validate
        address feeRecipient = ICroptoV2Factory(factory).feeToSetter();
        require(feeRecipient != address(0), "CroptoDexV2Router: INVALID_FEE_RECIPIENT");

        // Calculate amounts and commission
        uint256 commissionAmount;
        (amounts, commissionAmount) = CroptoV2Library.getAmountsOut(factory, amountIn, path, commissionRate);
        
        // Check for sufficient output amount BEFORE performing the swap
        require(amounts[amounts.length - 1] >= amountOutMin, "CroptoDexV2Router: INSUFFICIENT_OUTPUT_AMOUNT");

        // Transfer commission to fee recipient
        TransferHelper.safeTransferFrom(
            path[0],
            msg.sender,
            feeRecipient,
            commissionAmount
        );

        // Transfer swap amount to the first pair
        TransferHelper.safeTransferFrom(
            path[0],
            msg.sender,
            pairAddress,
            amounts[0]
        );

        // Perform the swap
        _swap(amounts, path, address(this));

        // Check WETH balance and withdraw
        uint256 wethBalance = IERC20(WETH).balanceOf(address(this));
        IWETH(WETH).withdraw(wethBalance);
        
        // Use a reentrancy guard pattern - update state before external calls
        transactions.push(TransactionData({
            commissionValue: commissionAmount,
            createAddress: msg.sender,
            timestamp: block.timestamp,
            tokenOne: path[0],
            tokenTwo: path[1],
            poolAddress: pairAddress
        }));

        emit TransactionRecorded(
            commissionAmount,
            msg.sender,
            block.timestamp,
            pairAddress,
            path[0],
            path[1]
        );
        
        // Transfer ETH last (to prevent reentrancy)
        TransferHelper.safeTransferETH(to, wethBalance);
        
        return amounts;
    }

    function swapETHForExactTokens(
        uint256 amountOut,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external payable virtual override ensure(deadline) returns (uint256[] memory amounts) {
        require(path[0] == WETH, "CroptoDexV2Router: INVALID_PATH");

        address pairAddress = CroptoV2Library.pairFor(factory, path[0], path[1]);
        require(pairStatus[pairAddress], "CroptoDexV2Router: PAIR_INACTIVE");

        amounts = CroptoV2Library.getAmountsIn(factory, amountOut, path);

        // Adjust input amount to include commission
        uint256 commissionAmount = amounts[0] * commissionRate / 10000;
        uint256 totalRequiredAmount = amounts[0] - commissionAmount;

        require(totalRequiredAmount <= msg.value, "CroptoDexV2Router: EXCESSIVE_INPUT_AMOUNT");

        // Record transaction
        transactions.push(TransactionData({
            commissionValue: commissionAmount,
            createAddress: msg.sender,
            timestamp: block.timestamp,
            tokenOne: path[0],
            tokenTwo: path[1],
            poolAddress: pairAddress
        }));

        emit TransactionRecorded(
            commissionAmount,
            msg.sender,
            block.timestamp,
            pairAddress,
            path[0],
            path[1]
        );

        // Get fee recipient
        address feeRecipient = ICroptoV2Factory(factory).feeToSetter();
        require(feeRecipient != address(0), "CroptoDexV2Router: INVALID_FEE_RECIPIENT");

        // Wrap ETH into WETH
        // IWETH(WETH).deposit{value: totalRequiredAmount}();
        IWETH(WETH).deposit{value: amounts[0]}();

        // Transfer commission and input to respective destinations
        require(IWETH(WETH).transfer(feeRecipient, commissionAmount), "CroptoDexV2Router: COMMISSION_TRANSFER_FAILED");
        require(IWETH(WETH).transfer(pairAddress, amounts[0]), "CroptoDexV2Router: WETH_TRANSFER_FAILED");

        // Perform swap
        _swap(amounts, path, to);

        // Refund any remaining ETH (e.g. excess sent beyond totalRequiredAmount)
        if (msg.value > totalRequiredAmount) {
            TransferHelper.safeTransferETH(msg.sender, msg.value - totalRequiredAmount);
        }
    }
    function _swapSupportingFeeOnTransferTokens(address[] memory path, address _to) internal virtual returns (uint256 totalCommissionAmount) {
        totalCommissionAmount = 0;
        for (uint256 i; i < path.length - 1; i++) {
            (address input, address output) = (path[i], path[i + 1]);
            (address token0, ) = CroptoV2Library.sortTokens(input, output);
            ICroptoV2Pair pair = ICroptoV2Pair(CroptoV2Library.pairFor(factory, input, output));
            uint256 amountInput;
            uint256 amountOutput;
            {
                (uint256 reserve0, uint256 reserve1, ) = pair.getReserves();
                (uint256 reserveInput, uint256 reserveOutput) = input == token0
                    ? (reserve0, reserve1)
                    : (reserve1, reserve0);
                amountInput = IERC20(input).balanceOf(address(pair)).sub(reserveInput);
                
                uint256 commissionAmount;
                // Use dynamic commission rate
                (amountOutput, commissionAmount) = CroptoV2Library.getAmountOut(amountInput, reserveInput, reserveOutput, commissionRate);

                totalCommissionAmount += commissionAmount;
            }

            (uint256 amount0Out, uint256 amount1Out) = input == token0
                ? (uint256(0), amountOutput)
                : (amountOutput, uint256(0));
            address to = i < path.length - 2 ? CroptoV2Library.pairFor(factory, output, path[i + 2]) : _to;
            pair.swap(amount0Out, amount1Out, to, new bytes(0));
        }
    }

  // Create a struct to hold intermediate values
    struct SwapParams {
        uint256 commissionAmount;
        uint256 swapAmount;
        address feeRecipient;
        // bytes32 typeHash;
        uint256 balanceBefore;
        address pairAddress;
    }

    function swapExactTokensForTokensSupportingFeeOnTransferTokens(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external virtual override ensure(deadline) {
        // Create a struct to reduce local variables on the stack
        SwapParams memory params;
        
        // Calculate commission
        params.commissionAmount = (amountIn * commissionRateSwapExactTokensForTokensSupportingFeeOnTransferTokens) / 1000;
        params.swapAmount = amountIn - params.commissionAmount;
        
        // Get fee recipient
        params.feeRecipient = ICroptoV2Factory(factory).feeToSetter();
        
        // Calculate pair address once and store
        params.pairAddress = CroptoV2Library.pairFor(factory, path[0], path[1]);
        
        // Generate transaction hash
        // params.typeHash = keccak256(abi.encodePacked(blockhash(block.number-1), msg.sender, block.timestamp));
        
        // First transfer the commission
        TransferHelper.safeTransferFrom(
            path[0],
            msg.sender,
            params.feeRecipient,
            params.commissionAmount
        );
        
        // Then transfer the swap amount
        TransferHelper.safeTransferFrom(
            path[0],
            msg.sender,
            params.pairAddress,
            params.swapAmount
        );
        
        // Record balance before swap
        params.balanceBefore = IERC20(path[path.length - 1]).balanceOf(to);
        
        // Perform the swap
        _swapSupportingFeeOnTransferTokens(path, to);
        
        // Verify output amount
        // require(
        //     IERC20(path[path.length - 1]).balanceOf(to).sub(params.balanceBefore) >= amountOutMin,
        //     'CroptoDexV2Router: INSUFFICIENT_OUTPUT_AMOUNT'
        // );
        
        // Record transaction
        _recordTransaction(
            params.commissionAmount,
            msg.sender,
            path[0],
            path[1],
            params.pairAddress
            // params.typeHash
        );
    }

    // Helper function to record transaction
    function _recordTransaction(
        uint256 commissionAmount,
        address sender,
        address tokenOne,
        address tokenTwo,
        address pairAddress
        // bytes32 typeHash
    ) private {
        transactions.push(TransactionData({
            commissionValue: commissionAmount,
            createAddress: sender,
            timestamp: block.timestamp,
            tokenOne: tokenOne,
            tokenTwo: tokenTwo,
            poolAddress: pairAddress
        }));
        
        emit TransactionRecorded(
            commissionAmount,
            sender,
            block.timestamp,
            pairAddress,
            tokenOne,
            tokenTwo
        );
    }

    function swapExactETHForTokensSupportingFeeOnTransferTokens(
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external payable virtual override ensure(deadline) {
        require(path[0] == WETH, "CroptoDexV2Router: INVALID_PATH");

        uint256 amountIn = msg.value;
        require(amountIn > 0, "CroptoDexV2Router: INSUFFICIENT_INPUT_AMOUNT");

        // First wrap ETH to WETH
        IWETH(WETH).deposit{value: amountIn}();

        // Calculate commission AFTER deposit
        uint256 commissionAmount = (amountIn * commissionRate) / 1000;
        uint256 swapAmount = amountIn - commissionAmount;

        address feeRecipient = ICroptoV2Factory(factory).feeToSetter();
        address pairAddress = CroptoV2Library.pairFor(factory, path[0], path[1]);

        // Transfer commission to feeRecipient
        require(
            IWETH(WETH).transfer(feeRecipient, commissionAmount),
            "CroptoDexV2Router: COMMISSION_TRANSFER_FAILED"
        );

        // Transfer remaining WETH to the pair for swap
        require(
            IWETH(WETH).transfer(pairAddress, swapAmount),
            "CroptoDexV2Router: WETH_TRANSFER_FAILED"
        );

        uint256 balanceBefore = IERC20(path[path.length - 1]).balanceOf(to);

        _swapSupportingFeeOnTransferTokens(path, to);

        // require(
        //     IERC20(path[path.length - 1]).balanceOf(to) - balanceBefore >= amountOutMin,
        //     "CroptoDexV2Router: INSUFFICIENT_OUTPUT_AMOUNT"
        // );

        // Record transaction details
        _recordTransaction(
            commissionAmount,
            msg.sender,
            path[0],
            path[1],
            pairAddress
        );
    }


    function swapExactTokensForETHSupportingFeeOnTransferTokens(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external virtual override ensure(deadline) {
        require(path[path.length - 1] == WETH, "CroptoDexV2Router: INVALID_PATH");
        require(amountIn > 0, "CroptoDexV2Router: INSUFFICIENT_INPUT_AMOUNT");

        // Calculate commission
        uint256 commissionAmount = (amountIn * commissionRate) / 1000;
        uint256 swapAmount = amountIn - commissionAmount;

        address feeRecipient = ICroptoV2Factory(factory).feeToSetter();
        address pairAddress = CroptoV2Library.pairFor(factory, path[0], path[1]);
        address tokenTwo = path[path.length - 1]; // ✅ Create a new local variable

        // Transfer commission to feeRecipient
        TransferHelper.safeTransferFrom(
            path[0],
            msg.sender,
            feeRecipient,
            commissionAmount
        );

        // Transfer remaining tokens to the pair
        TransferHelper.safeTransferFrom(
            path[0],
            msg.sender,
            pairAddress,
            swapAmount
        );

        _swapSupportingFeeOnTransferTokens(path, address(this));

        uint256 amountOut = IERC20(WETH).balanceOf(address(this));
        require(amountOut >= amountOutMin, "CroptoDexV2Router: INSUFFICIENT_OUTPUT_AMOUNT");

        IWETH(WETH).withdraw(amountOut);
        TransferHelper.safeTransferETH(to, amountOut);

        // Record the commission transaction
        _recordTransaction(
            commissionAmount,
            msg.sender,
            path[0],
            tokenTwo,
            pairAddress
        );
    }


    // **** LIBRARY FUNCTIONS ****
    function quote(
        uint256 amountA,
        uint256 reserveA,
        uint256 reserveB
    ) public pure virtual override returns (uint256 amountB) {
        return CroptoV2Library.quote(amountA, reserveA, reserveB);
    }

    function getAmountOut(
        uint256 amountIn,
        uint256 reserveIn,
        uint256 reserveOut
    ) public view virtual override returns (uint256 amountOut) {
       (amountOut, ) = CroptoV2Library.getAmountOut(amountIn, reserveIn, reserveOut, commissionRate);
    }

    function getAmountIn(
        uint256 amountOut,
        uint256 reserveIn,
        uint256 reserveOut
    ) public pure virtual override returns (uint256 amountIn) {
        return CroptoV2Library.getAmountIn(amountOut, reserveIn, reserveOut);
    }

    function getAmountsOut(
        uint256 amountIn,
        address[] memory path
    ) public view virtual override returns (uint256[] memory amounts) {
      (amounts, ) = CroptoV2Library.getAmountsOut(factory, amountIn, path, commissionRate);
    }

    function getAmountsIn(
        uint256 amountOut,
        address[] memory path
    ) public view virtual override returns (uint256[] memory amounts) {
        return CroptoV2Library.getAmountsIn(factory, amountOut, path);
    }
    // // 25.03.2025 admin panelinde poolları kapatip acmak icin ekledigimiz method
    function UpdateStatus(address poolAddress, bool status) public onlyOwner {
        pairStatus[poolAddress] = status; //update pair status
        for (uint256 i = 0; i < allPairs.length; i++) { //update allPairs array
            if (allPairs[i].pairAddress == poolAddress) {
                if (status) {
                    allPairs[i].status = true;
                } else {
                    allPairs[i].status = false;
                }
                return; 
            }
        }
        revert("Pair not found");
    }

    // 25.03.2025 admin panel
    function getAllTransactions() external view returns (TransactionData[] memory) {
        return transactions;
    }

    // 25.03.2025 admin panel pool filtreleme
    function getTransactionsByPoolAddress(address poolAddress) external view returns (TransactionData[] memory) {
        uint256 count = 0;

        for (uint256 i = 0; i < transactions.length; i++) {
            if (transactions[i].poolAddress == poolAddress) {
                count++;
            }
        }

        TransactionData[] memory filteredTransactions = new TransactionData[](count);
        uint256 index = 0;

        for (uint256 i = 0; i < transactions.length; i++) {
            if (transactions[i].poolAddress == poolAddress) {
                filteredTransactions[index] = transactions[i];
                index++;
            }
        }

        return filteredTransactions;
    }

}
// SPDX-License-Identifier: UNLICENSED
// Flattened source downloaded from Etherscan
// Address: 0x63dcebd415a5d80d70d1e169190846a0dc909d76
// Contract Name: LGCMHBToken



// ============================================================
// FILE: StandardToken_LGCMHBToken.sol
// ============================================================
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * High-compat ERC20 + EIP-2612 Permit (no OZ)
 * - Template version: name/symbol/decimals/supply/contractName will be injected by backend
 */
contract LGCMHBToken {
    // ===================== ERC20 Storage =====================
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) private _allowances;
    uint256 private _totalSupply;

    // ===================== Hard-coded Metadata (injected) =====================
    string private constant _NAME = "Laeagcemhb";
    string private constant _SYMBOL = "LGCMHB";
    uint8  private constant _DECIMALS = 18;
    uint256 private constant _INITIAL_SUPPLY = 100000000;

    // Mint target: choose one
    bool private constant _MINT_TO_DEPLOYER = true;
    address private constant _FIXED_OWNER = 0x1111111111111111111111111111111111111111;

    // ===================== ERC20 Events =====================
    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    // ===================== Permit (EIP-2612) =====================
    bytes32 private constant _EIP712_DOMAIN_TYPEHASH =
    0x8b73c3c69bb8fe3d512ecc4cf759cc79239f7b179b0ffacaa9a75d522b39400f;

    bytes32 private constant _PERMIT_TYPEHASH =
    0x6e71edae12b1b97f4d1f60370fef10105fa2faae0126114a169c64845d6126c9;

    bytes32 private constant _VERSION_HASH =
    0xc89efdaa54c0f20c7adf612882df0950f5a951637e0307cdcb4c672f298b8bc6;

    bytes32 private immutable _NAME_HASH;

    uint256 private immutable _CACHED_CHAIN_ID;
    bytes32 private immutable _CACHED_DOMAIN_SEPARATOR;

    mapping(address => uint256) public nonces;

    constructor() {
        _NAME_HASH = keccak256(bytes(_NAME));

        _CACHED_CHAIN_ID = block.chainid;
        _CACHED_DOMAIN_SEPARATOR = _buildDomainSeparator(block.chainid);

        address owner = _MINT_TO_DEPLOYER ? msg.sender : _FIXED_OWNER;
        uint256 mintAmount = _INITIAL_SUPPLY * (10 ** uint256(_DECIMALS));
        _mint(owner, mintAmount);
    }

    function name() public pure returns (string memory) {return _NAME;}

    function symbol() public pure returns (string memory) {return _SYMBOL;}

    function decimals() public pure returns (uint8) {return _DECIMALS;}

    function totalSupply() public view returns (uint256) {return _totalSupply;}

    function balanceOf(address account) public view returns (uint256) {return _balances[account];}

    function allowance(address owner, address spender) public view returns (uint256) {return _allowances[owner][spender];}

    function transfer(address to, uint256 value) public returns (bool) {
        _transfer(msg.sender, to, value);
        return true;
    }

    function approve(address spender, uint256 value) public returns (bool) {
        _approve(msg.sender, spender, value);
        return true;
    }

    function transferFrom(address from, address to, uint256 value) public returns (bool) {
        _spendAllowance(from, msg.sender, value);
        _transfer(from, to, value);
        return true;
    }

    function increaseAllowance(address spender, uint256 addedValue) public returns (bool) {
        _approve(msg.sender, spender, _allowances[msg.sender][spender] + addedValue);
        return true;
    }

    function decreaseAllowance(address spender, uint256 subtractedValue) public returns (bool) {
        uint256 currentAllowance = _allowances[msg.sender][spender];
        require(currentAllowance >= subtractedValue, "ERC20: decreased allowance below zero");
        unchecked {_approve(msg.sender, spender, currentAllowance - subtractedValue);}
        return true;
    }

    function burn(uint256 value) external returns (bool) {
        _burn(msg.sender, value);
        return true;
    }

    function DOMAIN_SEPARATOR() public view returns (bytes32) {
        if (block.chainid == _CACHED_CHAIN_ID) {
            return _CACHED_DOMAIN_SEPARATOR;
        }
        return _buildDomainSeparator(block.chainid);
    }

    function permit(
        address owner,
        address spender,
        uint256 value,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external {
        _permit(owner, spender, value, deadline, v, r, s);
    }

    function permit(
        address owner,
        address spender,
        uint256 value,
        uint256 deadline,
        bytes calldata signature
    ) external {
        (uint8 v, bytes32 r, bytes32 s) = _splitSignature(signature);
        _permit(owner, spender, value, deadline, v, r, s);
    }

    function _permit(
        address owner,
        address spender,
        uint256 value,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) internal {
        require(owner != address(0), "Permit: owner zero");
        require(block.timestamp <= deadline, "Permit: expired deadline");

        uint256 nonce = nonces[owner]++;

        bytes32 structHash = keccak256(
            abi.encode(
                _PERMIT_TYPEHASH,
                owner,
                spender,
                value,
                nonce,
                deadline
            )
        );

        bytes32 digest = keccak256(
            abi.encodePacked(
                "\x19\x01",
                DOMAIN_SEPARATOR(),
                structHash
            )
        );

        address recovered = ecrecover(digest, v, r, s);
        require(recovered != address(0) && recovered == owner, "Permit: invalid signature");

        _approve(owner, spender, value);
    }

    function _buildDomainSeparator(uint256 chainId) internal view returns (bytes32) {
        return keccak256(
            abi.encode(
                _EIP712_DOMAIN_TYPEHASH,
                _NAME_HASH,
                _VERSION_HASH,
                chainId,
                address(this)
            )
        );
    }

    function _splitSignature(bytes calldata sig) internal pure returns (uint8 v, bytes32 r, bytes32 s) {
        if (sig.length == 65) {
            assembly {
                r := calldataload(sig.offset)
                s := calldataload(add(sig.offset, 32))
                v := byte(0, calldataload(add(sig.offset, 64)))
            }
            if (v < 27) v += 27;
            require(v == 27 || v == 28, "Permit: bad v");
            return (v, r, s);
        } else if (sig.length == 64) {
            bytes32 vs;
            assembly {
                r := calldataload(sig.offset)
                vs := calldataload(add(sig.offset, 32))
            }
            s = bytes32(uint256(vs) & 0x7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff);
            v = uint8((uint256(vs) >> 255) + 27);
            require(v == 27 || v == 28, "Permit: bad v");
            return (v, r, s);
        } else {
            revert("Permit: invalid signature length");
        }
    }

    function _transfer(address from, address to, uint256 value) internal {
        require(from != address(0), "ERC20: transfer from the zero address");
        require(to != address(0), "ERC20: transfer to the zero address");

        uint256 fromBalance = _balances[from];
        require(fromBalance >= value, "ERC20: transfer amount exceeds balance");

        unchecked {_balances[from] = fromBalance - value;}
        _balances[to] += value;

        emit Transfer(from, to, value);
    }

    function _approve(address owner, address spender, uint256 value) internal {
        require(owner != address(0), "ERC20: approve from the zero address");
        require(spender != address(0), "ERC20: approve to the zero address");

        _allowances[owner][spender] = value;
        emit Approval(owner, spender, value);
    }

    function _spendAllowance(address owner, address spender, uint256 value) internal {
        uint256 currentAllowance = _allowances[owner][spender];
        if (currentAllowance != type(uint256).max) {
            require(currentAllowance >= value, "ERC20: insufficient allowance");
            unchecked {
                uint256 newAllowance = currentAllowance - value;
                _allowances[owner][spender] = newAllowance;
                emit Approval(owner, spender, newAllowance);
            }
        }
    }

    function _mint(address account, uint256 value) internal {
        require(account != address(0), "ERC20: mint to the zero address");

        _totalSupply += value;
        unchecked {_balances[account] += value;}
        emit Transfer(address(0), account, value);
    }

    function _burn(address account, uint256 value) internal {
        require(account != address(0), "ERC20: burn from the zero address");

        uint256 bal = _balances[account];
        require(bal >= value, "ERC20: burn amount exceeds balance");

        unchecked {_balances[account] = bal - value;}
        _totalSupply -= value;

        emit Transfer(account, address(0), value);
    }
}

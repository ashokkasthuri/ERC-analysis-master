// SPDX-License-Identifier: UNLICENSED
// Flattened source downloaded from Etherscan
// Address: 0x88086d64f04d2b9762c9ce3fdae9c1908b4f2f4d
// Contract Name: SpegToken



// ============================================================
// FILE: library/IRandomSeedProvider.sol
// ============================================================
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

/// @title Interface for providing a random seed.
interface IRandomSeedProvider {
    /// @dev Returns a seed for pseudo-random generation.
    function randomSeed() external view returns (uint256);
}


// ============================================================
// FILE: library/RandomLib.sol
// ============================================================
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @dev Structure for pseudo-random generator state.
struct Random {
    uint seed;
    uint nonce;
}

/// @dev Library for pseudo-random number generation.
library RandomLibrary {
    /// @dev Generates the next pseudo-random number.
    /// @param random Generator state struct.
    function next(Random memory random) internal pure returns (uint) {
        return uint(keccak256(abi.encodePacked(random.seed, ++random.nonce)));
    }
}



// ============================================================
// FILE: solady/src/auth/Ownable.sol
// ============================================================
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.4;

/// @notice Simple single owner authorization mixin.
/// @author Solady (https://github.com/vectorized/solady/blob/main/src/auth/Ownable.sol)
///
/// @dev Note:
/// This implementation does NOT auto-initialize the owner to `msg.sender`.
/// You MUST call the `_initializeOwner` in the constructor / initializer.
///
/// While the ownable portion follows
/// [EIP-173](https://eips.ethereum.org/EIPS/eip-173) for compatibility,
/// the nomenclature for the 2-step ownership handover may be unique to this codebase.
abstract contract Ownable {
    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                       CUSTOM ERRORS                        */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev The caller is not authorized to call the function.
    error Unauthorized();

    /// @dev The `newOwner` cannot be the zero address.
    error NewOwnerIsZeroAddress();

    /// @dev The `pendingOwner` does not have a valid handover request.
    error NoHandoverRequest();

    /// @dev Cannot double-initialize.
    error AlreadyInitialized();

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                           EVENTS                           */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev The ownership is transferred from `oldOwner` to `newOwner`.
    /// This event is intentionally kept the same as OpenZeppelin's Ownable to be
    /// compatible with indexers and [EIP-173](https://eips.ethereum.org/EIPS/eip-173),
    /// despite it not being as lightweight as a single argument event.
    event OwnershipTransferred(address indexed oldOwner, address indexed newOwner);

    /// @dev An ownership handover to `pendingOwner` has been requested.
    event OwnershipHandoverRequested(address indexed pendingOwner);

    /// @dev The ownership handover to `pendingOwner` has been canceled.
    event OwnershipHandoverCanceled(address indexed pendingOwner);

    /// @dev `keccak256(bytes("OwnershipTransferred(address,address)"))`.
    uint256 private constant _OWNERSHIP_TRANSFERRED_EVENT_SIGNATURE =
        0x8be0079c531659141344cd1fd0a4f28419497f9722a3daafe3b4186f6b6457e0;

    /// @dev `keccak256(bytes("OwnershipHandoverRequested(address)"))`.
    uint256 private constant _OWNERSHIP_HANDOVER_REQUESTED_EVENT_SIGNATURE =
        0xdbf36a107da19e49527a7176a1babf963b4b0ff8cde35ee35d6cd8f1f9ac7e1d;

    /// @dev `keccak256(bytes("OwnershipHandoverCanceled(address)"))`.
    uint256 private constant _OWNERSHIP_HANDOVER_CANCELED_EVENT_SIGNATURE =
        0xfa7b8eab7da67f412cc9575ed43464468f9bfbae89d1675917346ca6d8fe3c92;

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                          STORAGE                           */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev The owner slot is given by:
    /// `bytes32(~uint256(uint32(bytes4(keccak256("_OWNER_SLOT_NOT")))))`.
    /// It is intentionally chosen to be a high value
    /// to avoid collision with lower slots.
    /// The choice of manual storage layout is to enable compatibility
    /// with both regular and upgradeable contracts.
    bytes32 internal constant _OWNER_SLOT =
        0xffffffffffffffffffffffffffffffffffffffffffffffffffffffff74873927;

    /// The ownership handover slot of `newOwner` is given by:
    /// ```
    ///     mstore(0x00, or(shl(96, user), _HANDOVER_SLOT_SEED))
    ///     let handoverSlot := keccak256(0x00, 0x20)
    /// ```
    /// It stores the expiry timestamp of the two-step ownership handover.
    uint256 private constant _HANDOVER_SLOT_SEED = 0x389a75e1;

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                     INTERNAL FUNCTIONS                     */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev Override to return true to make `_initializeOwner` prevent double-initialization.
    function _guardInitializeOwner() internal pure virtual returns (bool guard) {}

    /// @dev Initializes the owner directly without authorization guard.
    /// This function must be called upon initialization,
    /// regardless of whether the contract is upgradeable or not.
    /// This is to enable generalization to both regular and upgradeable contracts,
    /// and to save gas in case the initial owner is not the caller.
    /// For performance reasons, this function will not check if there
    /// is an existing owner.
    function _initializeOwner(address newOwner) internal virtual {
        if (_guardInitializeOwner()) {
            /// @solidity memory-safe-assembly
            assembly {
                let ownerSlot := _OWNER_SLOT
                if sload(ownerSlot) {
                    mstore(0x00, 0x0dc149f0) // `AlreadyInitialized()`.
                    revert(0x1c, 0x04)
                }
                // Clean the upper 96 bits.
                newOwner := shr(96, shl(96, newOwner))
                // Store the new value.
                sstore(ownerSlot, or(newOwner, shl(255, iszero(newOwner))))
                // Emit the {OwnershipTransferred} event.
                log3(0, 0, _OWNERSHIP_TRANSFERRED_EVENT_SIGNATURE, 0, newOwner)
            }
        } else {
            /// @solidity memory-safe-assembly
            assembly {
                // Clean the upper 96 bits.
                newOwner := shr(96, shl(96, newOwner))
                // Store the new value.
                sstore(_OWNER_SLOT, newOwner)
                // Emit the {OwnershipTransferred} event.
                log3(0, 0, _OWNERSHIP_TRANSFERRED_EVENT_SIGNATURE, 0, newOwner)
            }
        }
    }

    /// @dev Sets the owner directly without authorization guard.
    function _setOwner(address newOwner) internal virtual {
        if (_guardInitializeOwner()) {
            /// @solidity memory-safe-assembly
            assembly {
                let ownerSlot := _OWNER_SLOT
                // Clean the upper 96 bits.
                newOwner := shr(96, shl(96, newOwner))
                // Emit the {OwnershipTransferred} event.
                log3(0, 0, _OWNERSHIP_TRANSFERRED_EVENT_SIGNATURE, sload(ownerSlot), newOwner)
                // Store the new value.
                sstore(ownerSlot, or(newOwner, shl(255, iszero(newOwner))))
            }
        } else {
            /// @solidity memory-safe-assembly
            assembly {
                let ownerSlot := _OWNER_SLOT
                // Clean the upper 96 bits.
                newOwner := shr(96, shl(96, newOwner))
                // Emit the {OwnershipTransferred} event.
                log3(0, 0, _OWNERSHIP_TRANSFERRED_EVENT_SIGNATURE, sload(ownerSlot), newOwner)
                // Store the new value.
                sstore(ownerSlot, newOwner)
            }
        }
    }

    /// @dev Throws if the sender is not the owner.
    function _checkOwner() internal view virtual {
        /// @solidity memory-safe-assembly
        assembly {
            // If the caller is not the stored owner, revert.
            if iszero(eq(caller(), sload(_OWNER_SLOT))) {
                mstore(0x00, 0x82b42900) // `Unauthorized()`.
                revert(0x1c, 0x04)
            }
        }
    }

    /// @dev Returns how long a two-step ownership handover is valid for in seconds.
    /// Override to return a different value if needed.
    /// Made internal to conserve bytecode. Wrap it in a public function if needed.
    function _ownershipHandoverValidFor() internal view virtual returns (uint64) {
        return 48 * 3600;
    }

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                  PUBLIC UPDATE FUNCTIONS                   */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev Allows the owner to transfer the ownership to `newOwner`.
    function transferOwnership(address newOwner) public payable virtual onlyOwner {
        /// @solidity memory-safe-assembly
        assembly {
            if iszero(shl(96, newOwner)) {
                mstore(0x00, 0x7448fbae) // `NewOwnerIsZeroAddress()`.
                revert(0x1c, 0x04)
            }
        }
        _setOwner(newOwner);
    }

    /// @dev Allows the owner to renounce their ownership.
    function renounceOwnership() public payable virtual onlyOwner {
        _setOwner(address(0));
    }

    /// @dev Request a two-step ownership handover to the caller.
    /// The request will automatically expire in 48 hours (172800 seconds) by default.
    function requestOwnershipHandover() public payable virtual {
        unchecked {
            uint256 expires = block.timestamp + _ownershipHandoverValidFor();
            /// @solidity memory-safe-assembly
            assembly {
                // Compute and set the handover slot to `expires`.
                mstore(0x0c, _HANDOVER_SLOT_SEED)
                mstore(0x00, caller())
                sstore(keccak256(0x0c, 0x20), expires)
                // Emit the {OwnershipHandoverRequested} event.
                log2(0, 0, _OWNERSHIP_HANDOVER_REQUESTED_EVENT_SIGNATURE, caller())
            }
        }
    }

    /// @dev Cancels the two-step ownership handover to the caller, if any.
    function cancelOwnershipHandover() public payable virtual {
        /// @solidity memory-safe-assembly
        assembly {
            // Compute and set the handover slot to 0.
            mstore(0x0c, _HANDOVER_SLOT_SEED)
            mstore(0x00, caller())
            sstore(keccak256(0x0c, 0x20), 0)
            // Emit the {OwnershipHandoverCanceled} event.
            log2(0, 0, _OWNERSHIP_HANDOVER_CANCELED_EVENT_SIGNATURE, caller())
        }
    }

    /// @dev Allows the owner to complete the two-step ownership handover to `pendingOwner`.
    /// Reverts if there is no existing ownership handover requested by `pendingOwner`.
    function completeOwnershipHandover(address pendingOwner) public payable virtual onlyOwner {
        /// @solidity memory-safe-assembly
        assembly {
            // Compute and set the handover slot to 0.
            mstore(0x0c, _HANDOVER_SLOT_SEED)
            mstore(0x00, pendingOwner)
            let handoverSlot := keccak256(0x0c, 0x20)
            // If the handover does not exist, or has expired.
            if gt(timestamp(), sload(handoverSlot)) {
                mstore(0x00, 0x6f5e8818) // `NoHandoverRequest()`.
                revert(0x1c, 0x04)
            }
            // Set the handover slot to 0.
            sstore(handoverSlot, 0)
        }
        _setOwner(pendingOwner);
    }

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                   PUBLIC READ FUNCTIONS                    */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev Returns the owner of the contract.
    function owner() public view virtual returns (address result) {
        /// @solidity memory-safe-assembly
        assembly {
            result := sload(_OWNER_SLOT)
        }
    }

    /// @dev Returns the expiry timestamp for the two-step ownership handover to `pendingOwner`.
    function ownershipHandoverExpiresAt(address pendingOwner)
        public
        view
        virtual
        returns (uint256 result)
    {
        /// @solidity memory-safe-assembly
        assembly {
            // Compute the handover slot.
            mstore(0x0c, _HANDOVER_SLOT_SEED)
            mstore(0x00, pendingOwner)
            // Load the handover slot.
            result := sload(keccak256(0x0c, 0x20))
        }
    }

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                         MODIFIERS                          */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev Marks a function as only callable by the owner.
    modifier onlyOwner() virtual {
        _checkOwner();
        _;
    }
}



// ============================================================
// FILE: solady/src/tokens/ERC20.sol
// ============================================================
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.4;

/// @notice Simple ERC20 + EIP-2612 implementation.
/// @author Solady (https://github.com/vectorized/solady/blob/main/src/tokens/ERC20.sol)
/// @author Modified from Solmate (https://github.com/transmissions11/solmate/blob/main/src/tokens/ERC20.sol)
/// @author Modified from OpenZeppelin (https://github.com/OpenZeppelin/openzeppelin-contracts/blob/master/contracts/token/ERC20/ERC20.sol)
///
/// @dev Note:
/// - The ERC20 standard allows minting and transferring to and from the zero address,
///   minting and transferring zero tokens, as well as self-approvals.
///   For performance, this implementation WILL NOT revert for such actions.
///   Please add any checks with overrides if desired.
/// - The `permit` function uses the ecrecover precompile (0x1).
///
/// If you are overriding:
/// - NEVER violate the ERC20 invariant:
///   the total sum of all balances must be equal to `totalSupply()`.
/// - Check that the overridden function is actually used in the function you want to
///   change the behavior of. Much of the code has been manually inlined for performance.
abstract contract ERC20 {
    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                       CUSTOM ERRORS                        */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev The total supply has overflowed.
    error TotalSupplyOverflow();

    /// @dev The allowance has overflowed.
    error AllowanceOverflow();

    /// @dev The allowance has underflowed.
    error AllowanceUnderflow();

    /// @dev Insufficient balance.
    error InsufficientBalance();

    /// @dev Insufficient allowance.
    error InsufficientAllowance();

    /// @dev The permit is invalid.
    error InvalidPermit();

    /// @dev The permit has expired.
    error PermitExpired();

    /// @dev The allowance of Permit2 is fixed at infinity.
    error Permit2AllowanceIsFixedAtInfinity();

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                           EVENTS                           */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev Emitted when `amount` tokens is transferred from `from` to `to`.
    event Transfer(address indexed from, address indexed to, uint256 amount);

    /// @dev Emitted when `amount` tokens is approved by `owner` to be used by `spender`.
    event Approval(address indexed owner, address indexed spender, uint256 amount);

    /// @dev `keccak256(bytes("Transfer(address,address,uint256)"))`.
    uint256 private constant _TRANSFER_EVENT_SIGNATURE =
        0xddf252ad1be2c89b69c2b068fc378daa952ba7f163c4a11628f55a4df523b3ef;

    /// @dev `keccak256(bytes("Approval(address,address,uint256)"))`.
    uint256 private constant _APPROVAL_EVENT_SIGNATURE =
        0x8c5be1e5ebec7d5bd14f71427d1e84f3dd0314c0f7b2291e5b200ac8c7c3b925;

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                          STORAGE                           */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev The storage slot for the total supply.
    uint256 private constant _TOTAL_SUPPLY_SLOT = 0x05345cdf77eb68f44c;

    /// @dev The balance slot of `owner` is given by:
    /// ```
    ///     mstore(0x0c, _BALANCE_SLOT_SEED)
    ///     mstore(0x00, owner)
    ///     let balanceSlot := keccak256(0x0c, 0x20)
    /// ```
    uint256 private constant _BALANCE_SLOT_SEED = 0x87a211a2;

    /// @dev The allowance slot of (`owner`, `spender`) is given by:
    /// ```
    ///     mstore(0x20, spender)
    ///     mstore(0x0c, _ALLOWANCE_SLOT_SEED)
    ///     mstore(0x00, owner)
    ///     let allowanceSlot := keccak256(0x0c, 0x34)
    /// ```
    uint256 private constant _ALLOWANCE_SLOT_SEED = 0x7f5e9f20;

    /// @dev The nonce slot of `owner` is given by:
    /// ```
    ///     mstore(0x0c, _NONCES_SLOT_SEED)
    ///     mstore(0x00, owner)
    ///     let nonceSlot := keccak256(0x0c, 0x20)
    /// ```
    uint256 private constant _NONCES_SLOT_SEED = 0x38377508;

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                         CONSTANTS                          */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev `(_NONCES_SLOT_SEED << 16) | 0x1901`.
    uint256 private constant _NONCES_SLOT_SEED_WITH_SIGNATURE_PREFIX = 0x383775081901;

    /// @dev `keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)")`.
    bytes32 private constant _DOMAIN_TYPEHASH =
        0x8b73c3c69bb8fe3d512ecc4cf759cc79239f7b179b0ffacaa9a75d522b39400f;

    /// @dev `keccak256("1")`.
    /// If you need to use a different version, override `_versionHash`.
    bytes32 private constant _DEFAULT_VERSION_HASH =
        0xc89efdaa54c0f20c7adf612882df0950f5a951637e0307cdcb4c672f298b8bc6;

    /// @dev `keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)")`.
    bytes32 private constant _PERMIT_TYPEHASH =
        0x6e71edae12b1b97f4d1f60370fef10105fa2faae0126114a169c64845d6126c9;

    /// @dev The canonical Permit2 address.
    /// For signature-based allowance granting for single transaction ERC20 `transferFrom`.
    /// Enabled by default. To disable, override `_givePermit2InfiniteAllowance()`.
    /// [Github](https://github.com/Uniswap/permit2)
    /// [Etherscan](https://etherscan.io/address/0x000000000022D473030F116dDEE9F6B43aC78BA3)
    address internal constant _PERMIT2 = 0x000000000022D473030F116dDEE9F6B43aC78BA3;

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                       ERC20 METADATA                       */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev Returns the name of the token.
    function name() public view virtual returns (string memory);

    /// @dev Returns the symbol of the token.
    function symbol() public view virtual returns (string memory);

    /// @dev Returns the decimals places of the token.
    function decimals() public view virtual returns (uint8) {
        return 18;
    }

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                           ERC20                            */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev Returns the amount of tokens in existence.
    function totalSupply() public view virtual returns (uint256 result) {
        /// @solidity memory-safe-assembly
        assembly {
            result := sload(_TOTAL_SUPPLY_SLOT)
        }
    }

    /// @dev Returns the amount of tokens owned by `owner`.
    function balanceOf(address owner) public view virtual returns (uint256 result) {
        /// @solidity memory-safe-assembly
        assembly {
            mstore(0x0c, _BALANCE_SLOT_SEED)
            mstore(0x00, owner)
            result := sload(keccak256(0x0c, 0x20))
        }
    }

    /// @dev Returns the amount of tokens that `spender` can spend on behalf of `owner`.
    function allowance(address owner, address spender)
        public
        view
        virtual
        returns (uint256 result)
    {
        if (_givePermit2InfiniteAllowance()) {
            if (spender == _PERMIT2) return type(uint256).max;
        }
        /// @solidity memory-safe-assembly
        assembly {
            mstore(0x20, spender)
            mstore(0x0c, _ALLOWANCE_SLOT_SEED)
            mstore(0x00, owner)
            result := sload(keccak256(0x0c, 0x34))
        }
    }

    /// @dev Sets `amount` as the allowance of `spender` over the caller's tokens.
    ///
    /// Emits a {Approval} event.
    function approve(address spender, uint256 amount) public virtual returns (bool) {
        if (_givePermit2InfiniteAllowance()) {
            /// @solidity memory-safe-assembly
            assembly {
                // If `spender == _PERMIT2 && amount != type(uint256).max`.
                if iszero(or(xor(shr(96, shl(96, spender)), _PERMIT2), iszero(not(amount)))) {
                    mstore(0x00, 0x3f68539a) // `Permit2AllowanceIsFixedAtInfinity()`.
                    revert(0x1c, 0x04)
                }
            }
        }
        /// @solidity memory-safe-assembly
        assembly {
            // Compute the allowance slot and store the amount.
            mstore(0x20, spender)
            mstore(0x0c, _ALLOWANCE_SLOT_SEED)
            mstore(0x00, caller())
            sstore(keccak256(0x0c, 0x34), amount)
            // Emit the {Approval} event.
            mstore(0x00, amount)
            log3(0x00, 0x20, _APPROVAL_EVENT_SIGNATURE, caller(), shr(96, mload(0x2c)))
        }
        return true;
    }

    /// @dev Transfer `amount` tokens from the caller to `to`.
    ///
    /// Requirements:
    /// - `from` must at least have `amount`.
    ///
    /// Emits a {Transfer} event.
    function transfer(address to, uint256 amount) public virtual returns (bool) {
        _beforeTokenTransfer(msg.sender, to, amount);
        /// @solidity memory-safe-assembly
        assembly {
            // Compute the balance slot and load its value.
            mstore(0x0c, _BALANCE_SLOT_SEED)
            mstore(0x00, caller())
            let fromBalanceSlot := keccak256(0x0c, 0x20)
            let fromBalance := sload(fromBalanceSlot)
            // Revert if insufficient balance.
            if gt(amount, fromBalance) {
                mstore(0x00, 0xf4d678b8) // `InsufficientBalance()`.
                revert(0x1c, 0x04)
            }
            // Subtract and store the updated balance.
            sstore(fromBalanceSlot, sub(fromBalance, amount))
            // Compute the balance slot of `to`.
            mstore(0x00, to)
            let toBalanceSlot := keccak256(0x0c, 0x20)
            // Add and store the updated balance of `to`.
            // Will not overflow because the sum of all user balances
            // cannot exceed the maximum uint256 value.
            sstore(toBalanceSlot, add(sload(toBalanceSlot), amount))
            // Emit the {Transfer} event.
            mstore(0x20, amount)
            log3(0x20, 0x20, _TRANSFER_EVENT_SIGNATURE, caller(), shr(96, mload(0x0c)))
        }
        _afterTokenTransfer(msg.sender, to, amount);
        return true;
    }

    /// @dev Transfers `amount` tokens from `from` to `to`.
    ///
    /// Note: Does not update the allowance if it is the maximum uint256 value.
    ///
    /// Requirements:
    /// - `from` must at least have `amount`.
    /// - The caller must have at least `amount` of allowance to transfer the tokens of `from`.
    ///
    /// Emits a {Transfer} event.
    function transferFrom(address from, address to, uint256 amount) public virtual returns (bool) {
        _beforeTokenTransfer(from, to, amount);
        // Code duplication is for zero-cost abstraction if possible.
        if (_givePermit2InfiniteAllowance()) {
            /// @solidity memory-safe-assembly
            assembly {
                let from_ := shl(96, from)
                if iszero(eq(caller(), _PERMIT2)) {
                    // Compute the allowance slot and load its value.
                    mstore(0x20, caller())
                    mstore(0x0c, or(from_, _ALLOWANCE_SLOT_SEED))
                    let allowanceSlot := keccak256(0x0c, 0x34)
                    let allowance_ := sload(allowanceSlot)
                    // If the allowance is not the maximum uint256 value.
                    if not(allowance_) {
                        // Revert if the amount to be transferred exceeds the allowance.
                        if gt(amount, allowance_) {
                            mstore(0x00, 0x13be252b) // `InsufficientAllowance()`.
                            revert(0x1c, 0x04)
                        }
                        // Subtract and store the updated allowance.
                        sstore(allowanceSlot, sub(allowance_, amount))
                    }
                }
                // Compute the balance slot and load its value.
                mstore(0x0c, or(from_, _BALANCE_SLOT_SEED))
                let fromBalanceSlot := keccak256(0x0c, 0x20)
                let fromBalance := sload(fromBalanceSlot)
                // Revert if insufficient balance.
                if gt(amount, fromBalance) {
                    mstore(0x00, 0xf4d678b8) // `InsufficientBalance()`.
                    revert(0x1c, 0x04)
                }
                // Subtract and store the updated balance.
                sstore(fromBalanceSlot, sub(fromBalance, amount))
                // Compute the balance slot of `to`.
                mstore(0x00, to)
                let toBalanceSlot := keccak256(0x0c, 0x20)
                // Add and store the updated balance of `to`.
                // Will not overflow because the sum of all user balances
                // cannot exceed the maximum uint256 value.
                sstore(toBalanceSlot, add(sload(toBalanceSlot), amount))
                // Emit the {Transfer} event.
                mstore(0x20, amount)
                log3(0x20, 0x20, _TRANSFER_EVENT_SIGNATURE, shr(96, from_), shr(96, mload(0x0c)))
            }
        } else {
            /// @solidity memory-safe-assembly
            assembly {
                let from_ := shl(96, from)
                // Compute the allowance slot and load its value.
                mstore(0x20, caller())
                mstore(0x0c, or(from_, _ALLOWANCE_SLOT_SEED))
                let allowanceSlot := keccak256(0x0c, 0x34)
                let allowance_ := sload(allowanceSlot)
                // If the allowance is not the maximum uint256 value.
                if not(allowance_) {
                    // Revert if the amount to be transferred exceeds the allowance.
                    if gt(amount, allowance_) {
                        mstore(0x00, 0x13be252b) // `InsufficientAllowance()`.
                        revert(0x1c, 0x04)
                    }
                    // Subtract and store the updated allowance.
                    sstore(allowanceSlot, sub(allowance_, amount))
                }
                // Compute the balance slot and load its value.
                mstore(0x0c, or(from_, _BALANCE_SLOT_SEED))
                let fromBalanceSlot := keccak256(0x0c, 0x20)
                let fromBalance := sload(fromBalanceSlot)
                // Revert if insufficient balance.
                if gt(amount, fromBalance) {
                    mstore(0x00, 0xf4d678b8) // `InsufficientBalance()`.
                    revert(0x1c, 0x04)
                }
                // Subtract and store the updated balance.
                sstore(fromBalanceSlot, sub(fromBalance, amount))
                // Compute the balance slot of `to`.
                mstore(0x00, to)
                let toBalanceSlot := keccak256(0x0c, 0x20)
                // Add and store the updated balance of `to`.
                // Will not overflow because the sum of all user balances
                // cannot exceed the maximum uint256 value.
                sstore(toBalanceSlot, add(sload(toBalanceSlot), amount))
                // Emit the {Transfer} event.
                mstore(0x20, amount)
                log3(0x20, 0x20, _TRANSFER_EVENT_SIGNATURE, shr(96, from_), shr(96, mload(0x0c)))
            }
        }
        _afterTokenTransfer(from, to, amount);
        return true;
    }

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                          EIP-2612                          */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev For more performance, override to return the constant value
    /// of `keccak256(bytes(name()))` if `name()` will never change.
    function _constantNameHash() internal view virtual returns (bytes32 result) {}

    /// @dev If you need a different value, override this function.
    function _versionHash() internal view virtual returns (bytes32 result) {
        result = _DEFAULT_VERSION_HASH;
    }

    /// @dev For inheriting contracts to increment the nonce.
    function _incrementNonce(address owner) internal virtual {
        /// @solidity memory-safe-assembly
        assembly {
            mstore(0x0c, _NONCES_SLOT_SEED)
            mstore(0x00, owner)
            let nonceSlot := keccak256(0x0c, 0x20)
            sstore(nonceSlot, add(1, sload(nonceSlot)))
        }
    }

    /// @dev Returns the current nonce for `owner`.
    /// This value is used to compute the signature for EIP-2612 permit.
    function nonces(address owner) public view virtual returns (uint256 result) {
        /// @solidity memory-safe-assembly
        assembly {
            // Compute the nonce slot and load its value.
            mstore(0x0c, _NONCES_SLOT_SEED)
            mstore(0x00, owner)
            result := sload(keccak256(0x0c, 0x20))
        }
    }

    /// @dev Sets `value` as the allowance of `spender` over the tokens of `owner`,
    /// authorized by a signed approval by `owner`.
    ///
    /// Emits a {Approval} event.
    function permit(
        address owner,
        address spender,
        uint256 value,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) public virtual {
        if (_givePermit2InfiniteAllowance()) {
            /// @solidity memory-safe-assembly
            assembly {
                // If `spender == _PERMIT2 && value != type(uint256).max`.
                if iszero(or(xor(shr(96, shl(96, spender)), _PERMIT2), iszero(not(value)))) {
                    mstore(0x00, 0x3f68539a) // `Permit2AllowanceIsFixedAtInfinity()`.
                    revert(0x1c, 0x04)
                }
            }
        }
        bytes32 nameHash = _constantNameHash();
        //  We simply calculate it on-the-fly to allow for cases where the `name` may change.
        if (nameHash == bytes32(0)) nameHash = keccak256(bytes(name()));
        bytes32 versionHash = _versionHash();
        /// @solidity memory-safe-assembly
        assembly {
            // Revert if the block timestamp is greater than `deadline`.
            if gt(timestamp(), deadline) {
                mstore(0x00, 0x1a15a3cc) // `PermitExpired()`.
                revert(0x1c, 0x04)
            }
            let m := mload(0x40) // Grab the free memory pointer.
            // Clean the upper 96 bits.
            owner := shr(96, shl(96, owner))
            spender := shr(96, shl(96, spender))
            // Compute the nonce slot and load its value.
            mstore(0x0e, _NONCES_SLOT_SEED_WITH_SIGNATURE_PREFIX)
            mstore(0x00, owner)
            let nonceSlot := keccak256(0x0c, 0x20)
            let nonceValue := sload(nonceSlot)
            // Prepare the domain separator.
            mstore(m, _DOMAIN_TYPEHASH)
            mstore(add(m, 0x20), nameHash)
            mstore(add(m, 0x40), versionHash)
            mstore(add(m, 0x60), chainid())
            mstore(add(m, 0x80), address())
            mstore(0x2e, keccak256(m, 0xa0))
            // Prepare the struct hash.
            mstore(m, _PERMIT_TYPEHASH)
            mstore(add(m, 0x20), owner)
            mstore(add(m, 0x40), spender)
            mstore(add(m, 0x60), value)
            mstore(add(m, 0x80), nonceValue)
            mstore(add(m, 0xa0), deadline)
            mstore(0x4e, keccak256(m, 0xc0))
            // Prepare the ecrecover calldata.
            mstore(0x00, keccak256(0x2c, 0x42))
            mstore(0x20, and(0xff, v))
            mstore(0x40, r)
            mstore(0x60, s)
            let t := staticcall(gas(), 1, 0x00, 0x80, 0x20, 0x20)
            // If the ecrecover fails, the returndatasize will be 0x00,
            // `owner` will be checked if it equals the hash at 0x00,
            // which evaluates to false (i.e. 0), and we will revert.
            // If the ecrecover succeeds, the returndatasize will be 0x20,
            // `owner` will be compared against the returned address at 0x20.
            if iszero(eq(mload(returndatasize()), owner)) {
                mstore(0x00, 0xddafbaef) // `InvalidPermit()`.
                revert(0x1c, 0x04)
            }
            // Increment and store the updated nonce.
            sstore(nonceSlot, add(nonceValue, t)) // `t` is 1 if ecrecover succeeds.
            // Compute the allowance slot and store the value.
            // The `owner` is already at slot 0x20.
            mstore(0x40, or(shl(160, _ALLOWANCE_SLOT_SEED), spender))
            sstore(keccak256(0x2c, 0x34), value)
            // Emit the {Approval} event.
            log3(add(m, 0x60), 0x20, _APPROVAL_EVENT_SIGNATURE, owner, spender)
            mstore(0x40, m) // Restore the free memory pointer.
            mstore(0x60, 0) // Restore the zero pointer.
        }
    }

    /// @dev Returns the EIP-712 domain separator for the EIP-2612 permit.
    function DOMAIN_SEPARATOR() public view virtual returns (bytes32 result) {
        bytes32 nameHash = _constantNameHash();
        //  We simply calculate it on-the-fly to allow for cases where the `name` may change.
        if (nameHash == bytes32(0)) nameHash = keccak256(bytes(name()));
        bytes32 versionHash = _versionHash();
        /// @solidity memory-safe-assembly
        assembly {
            let m := mload(0x40) // Grab the free memory pointer.
            mstore(m, _DOMAIN_TYPEHASH)
            mstore(add(m, 0x20), nameHash)
            mstore(add(m, 0x40), versionHash)
            mstore(add(m, 0x60), chainid())
            mstore(add(m, 0x80), address())
            result := keccak256(m, 0xa0)
        }
    }

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                  INTERNAL MINT FUNCTIONS                   */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev Mints `amount` tokens to `to`, increasing the total supply.
    ///
    /// Emits a {Transfer} event.
    function _mint(address to, uint256 amount) internal virtual {
        _beforeTokenTransfer(address(0), to, amount);
        /// @solidity memory-safe-assembly
        assembly {
            let totalSupplyBefore := sload(_TOTAL_SUPPLY_SLOT)
            let totalSupplyAfter := add(totalSupplyBefore, amount)
            // Revert if the total supply overflows.
            if lt(totalSupplyAfter, totalSupplyBefore) {
                mstore(0x00, 0xe5cfe957) // `TotalSupplyOverflow()`.
                revert(0x1c, 0x04)
            }
            // Store the updated total supply.
            sstore(_TOTAL_SUPPLY_SLOT, totalSupplyAfter)
            // Compute the balance slot and load its value.
            mstore(0x0c, _BALANCE_SLOT_SEED)
            mstore(0x00, to)
            let toBalanceSlot := keccak256(0x0c, 0x20)
            // Add and store the updated balance.
            sstore(toBalanceSlot, add(sload(toBalanceSlot), amount))
            // Emit the {Transfer} event.
            mstore(0x20, amount)
            log3(0x20, 0x20, _TRANSFER_EVENT_SIGNATURE, 0, shr(96, mload(0x0c)))
        }
        _afterTokenTransfer(address(0), to, amount);
    }

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                  INTERNAL BURN FUNCTIONS                   */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev Burns `amount` tokens from `from`, reducing the total supply.
    ///
    /// Emits a {Transfer} event.
    function _burn(address from, uint256 amount) internal virtual {
        _beforeTokenTransfer(from, address(0), amount);
        /// @solidity memory-safe-assembly
        assembly {
            // Compute the balance slot and load its value.
            mstore(0x0c, _BALANCE_SLOT_SEED)
            mstore(0x00, from)
            let fromBalanceSlot := keccak256(0x0c, 0x20)
            let fromBalance := sload(fromBalanceSlot)
            // Revert if insufficient balance.
            if gt(amount, fromBalance) {
                mstore(0x00, 0xf4d678b8) // `InsufficientBalance()`.
                revert(0x1c, 0x04)
            }
            // Subtract and store the updated balance.
            sstore(fromBalanceSlot, sub(fromBalance, amount))
            // Subtract and store the updated total supply.
            sstore(_TOTAL_SUPPLY_SLOT, sub(sload(_TOTAL_SUPPLY_SLOT), amount))
            // Emit the {Transfer} event.
            mstore(0x00, amount)
            log3(0x00, 0x20, _TRANSFER_EVENT_SIGNATURE, shr(96, shl(96, from)), 0)
        }
        _afterTokenTransfer(from, address(0), amount);
    }

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                INTERNAL TRANSFER FUNCTIONS                 */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev Moves `amount` of tokens from `from` to `to`.
    function _transfer(address from, address to, uint256 amount) internal virtual {
        _beforeTokenTransfer(from, to, amount);
        /// @solidity memory-safe-assembly
        assembly {
            let from_ := shl(96, from)
            // Compute the balance slot and load its value.
            mstore(0x0c, or(from_, _BALANCE_SLOT_SEED))
            let fromBalanceSlot := keccak256(0x0c, 0x20)
            let fromBalance := sload(fromBalanceSlot)
            // Revert if insufficient balance.
            if gt(amount, fromBalance) {
                mstore(0x00, 0xf4d678b8) // `InsufficientBalance()`.
                revert(0x1c, 0x04)
            }
            // Subtract and store the updated balance.
            sstore(fromBalanceSlot, sub(fromBalance, amount))
            // Compute the balance slot of `to`.
            mstore(0x00, to)
            let toBalanceSlot := keccak256(0x0c, 0x20)
            // Add and store the updated balance of `to`.
            // Will not overflow because the sum of all user balances
            // cannot exceed the maximum uint256 value.
            sstore(toBalanceSlot, add(sload(toBalanceSlot), amount))
            // Emit the {Transfer} event.
            mstore(0x20, amount)
            log3(0x20, 0x20, _TRANSFER_EVENT_SIGNATURE, shr(96, from_), shr(96, mload(0x0c)))
        }
        _afterTokenTransfer(from, to, amount);
    }

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                INTERNAL ALLOWANCE FUNCTIONS                */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev Updates the allowance of `owner` for `spender` based on spent `amount`.
    function _spendAllowance(address owner, address spender, uint256 amount) internal virtual {
        if (_givePermit2InfiniteAllowance()) {
            if (spender == _PERMIT2) return; // Do nothing, as allowance is infinite.
        }
        /// @solidity memory-safe-assembly
        assembly {
            // Compute the allowance slot and load its value.
            mstore(0x20, spender)
            mstore(0x0c, _ALLOWANCE_SLOT_SEED)
            mstore(0x00, owner)
            let allowanceSlot := keccak256(0x0c, 0x34)
            let allowance_ := sload(allowanceSlot)
            // If the allowance is not the maximum uint256 value.
            if not(allowance_) {
                // Revert if the amount to be transferred exceeds the allowance.
                if gt(amount, allowance_) {
                    mstore(0x00, 0x13be252b) // `InsufficientAllowance()`.
                    revert(0x1c, 0x04)
                }
                // Subtract and store the updated allowance.
                sstore(allowanceSlot, sub(allowance_, amount))
            }
        }
    }

    /// @dev Sets `amount` as the allowance of `spender` over the tokens of `owner`.
    ///
    /// Emits a {Approval} event.
    function _approve(address owner, address spender, uint256 amount) internal virtual {
        if (_givePermit2InfiniteAllowance()) {
            /// @solidity memory-safe-assembly
            assembly {
                // If `spender == _PERMIT2 && amount != type(uint256).max`.
                if iszero(or(xor(shr(96, shl(96, spender)), _PERMIT2), iszero(not(amount)))) {
                    mstore(0x00, 0x3f68539a) // `Permit2AllowanceIsFixedAtInfinity()`.
                    revert(0x1c, 0x04)
                }
            }
        }
        /// @solidity memory-safe-assembly
        assembly {
            let owner_ := shl(96, owner)
            // Compute the allowance slot and store the amount.
            mstore(0x20, spender)
            mstore(0x0c, or(owner_, _ALLOWANCE_SLOT_SEED))
            sstore(keccak256(0x0c, 0x34), amount)
            // Emit the {Approval} event.
            mstore(0x00, amount)
            log3(0x00, 0x20, _APPROVAL_EVENT_SIGNATURE, shr(96, owner_), shr(96, mload(0x2c)))
        }
    }

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                     HOOKS TO OVERRIDE                      */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev Hook that is called before any transfer of tokens.
    /// This includes minting and burning.
    function _beforeTokenTransfer(address from, address to, uint256 amount) internal virtual {}

    /// @dev Hook that is called after any transfer of tokens.
    /// This includes minting and burning.
    function _afterTokenTransfer(address from, address to, uint256 amount) internal virtual {}

    /*´:°•.°+.*•´.*:˚.°*.˚•´.°:°•.°•.*•´.*:˚.°*.˚•´.°:°•.°+.*•´.*:*/
    /*                          PERMIT2                           */
    /*.•°:°.´+˚.*°.˚:*.´•*.+°.•°:´*.´•*.•°.•°:°.´:•˚°.*°.˚:*.´+°.•*/

    /// @dev Returns whether to fix the Permit2 contract's allowance at infinity.
    ///
    /// This value should be kept constant after contract initialization,
    /// or else the actual allowance values may not match with the {Approval} events.
    /// For best performance, return a compile-time constant for zero-cost abstraction.
    function _givePermit2InfiniteAllowance() internal view virtual returns (bool) {
        return true;
    }
}



// ============================================================
// FILE: spegs/ISpeg.sol
// ============================================================
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @dev Speg data structure.
struct SpegSeedData {
    /// @dev Speg ID.
    uint256 id;
    /// @dev Speg seed.
    uint256 seed;
}

/// @dev Speg collection interface.
/// Each owner has a list of Spegs with unique IDs and seed values.
interface ISpeg {
    /// @dev Error when the caller doesn't own the Speg.
    error NotSpegOwner();
    /// @dev Error when Speg index is out of range.
    error SpegIndexOutOfRange();

    /// @dev Speg mint event.
    event OnSpegMinted(address indexed owner, uint spegId);
    /// @dev Speg burn event.
    event OnSpegBurned(address indexed owner, uint spegId);
    /// @dev Speg transfer event.
    event OnSpegTransfer(address indexed from, address indexed to, uint spegId);

    /// @dev Total Speg count.
    function SpegsTotalCount() external view returns (uint);
    /// @dev Total holder count.
    function HoldersCount() external view returns (uint);
    /// @dev Speg count for an owner.
    function OwnerSpegsCount(address owner) external view returns (uint);
    /// @dev Returns a paginated list of Spegs.
    /// @param owner Owner address
    /// @param page Page number
    /// @param pageSize Page size
    function OwnerSpegsPage(address owner, uint page, uint pageSize) external view returns (SpegSeedData[] memory spegs);
    /// @dev Speg for an owner by index.
    /// @param owner Owner address
    /// @param index Speg index
    function OwnerSpeg(address owner, uint index) external view returns (SpegSeedData memory);
    /// @dev Speg index for an owner by ID.
    /// @param owner Owner address
    /// @param spegId Speg ID
    function OwnerSpegIndex(address owner, uint spegId) external view returns (uint index);
    /// @dev Reorders caller's Speg. Shifts all items left/right (may be gas-inefficient).
    /// @param spegId Speg ID to reorder
    /// @param newIndex New index
    function ReorderSpeg(uint spegId, uint newIndex) external;
    /// @dev Reorders caller's Speg. Gas-optimized swap without shifting.
    /// @param spegId Speg ID to reorder
    /// @param newIndex New index or swap index
    function ReorderSpegPair(uint spegId, uint newIndex) external;
    /// @dev Checks if the owner owns a Speg by ID.
    function OwnerOwns(address owner, uint spegId) external view returns (bool);
    /// @dev Checks if the owner is a holder.
    function IsHolder(address owner) external view returns (bool);
    /// @dev Holder by index.
    function Holder(uint index) external view returns (address);
    /// @dev Holder number by address.
    function HolderNumber(address owner) external view returns (uint);

    /// @dev Transfers a Speg to an address. One token is transferred with the Speg.
    /// @param to Recipient address
    /// @param spegId Speg ID
    function transferSpeg(address to, uint spegId) external;
    /// @dev Transfers multiple Spegs. Transfers the same number of tokens.
    /// @param to Recipient address
    /// @param spegIds Array of Speg IDs
    function transferSpegsList(
        address to,
        uint[] calldata spegIds
    ) external;
}



// ============================================================
// FILE: spegs/Speg.sol
// ============================================================
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./ISpeg.sol";
import "../svg_generation/SpegMetadata.sol";
import "../svg_generation/IImageParams.sol";
import "../library/RandomLib.sol";
import "../library/IRandomSeedProvider.sol";

/// @dev Allows creating and storing Spegs by owner address.
/// @notice Speg is a set of data that defines the token appearance.
/// @notice To save storage, Speg is stored as an encoded uint256 (non-zero).
/// @notice A list of Speg holders is maintained.
/// Each Speg has a unique non-zero ID.
/// By ID you can get the encoded Speg and decode it into SpegMetadata.
contract Speg is ISpeg {
    using RandomLibrary for Random;

    // all Spegs
    mapping(uint spegId => uint256 seed) _spegs; // encoded Spegs by ID

    // Spegs for each owner
    mapping(address owner => uint) _counts; // Speg count per owner
    mapping(address owner => mapping(uint index => uint256 spegId)) _ownedSpegs; // Speg by owner index
    mapping(address owner => mapping(uint spegId => uint index)) _ownedSpegsIndexes; // Speg indices by ID
    mapping(address owner => mapping(uint spegId => bool isOwn)) _owns; // ownership by Speg ID

    // Speg holders list
    mapping(uint index => address user) _holderList;
    mapping(address user => uint index) _holderListNumbers; // holder number in list (0 means not a holder)

    uint _spegsTotalCount; // total Speg count
    uint _holdersCount; // total holder count
    IRandomSeedProvider public randomSeedProvider; // random seed provider

    /// @dev Image parameters provider (element counts and palette sizes).
    IImageParams public imageParams;

    /// @dev Inserts an existing Speg (by spegId) into the owner's list.
    /// @notice Seed must already exist in _spegs[spegId].
    function _insertExistingSpegToOwner(address owner, uint spegId) internal {
        // add to owner's list
        _ownedSpegs[owner][_counts[owner]] = spegId;
        _ownedSpegsIndexes[owner][spegId] = _counts[owner];
        _counts[owner]++;
        _owns[owner][spegId] = true;

        // add owner to holder list if not present
        if (!IsHolder(owner)) {
            _holderList[_holdersCount] = owner;
            _holderListNumbers[owner] = ++_holdersCount;
        }
    }

    /// @dev Removes Speg from owner's list (but does NOT delete the seed).
    function _removeSpegFromOwner(address owner, uint spegId) internal {
        // index of the removed item
        uint idx = _ownedSpegsIndexes[owner][spegId];
        uint lastIdx = _counts[owner] - 1;

        if (idx != lastIdx) {
            // swap-with-last to keep list compact
            uint256 lastId = _ownedSpegs[owner][lastIdx];
            _ownedSpegs[owner][idx] = lastId;
            _ownedSpegsIndexes[owner][lastId] = idx;
        }

        // clear last slot and indices
        delete _ownedSpegs[owner][lastIdx];
        delete _ownedSpegsIndexes[owner][spegId];

        _counts[owner]--;
        _owns[owner][spegId] = false;

        // remove owner from holder list if they own none
        if (_counts[owner] == 0 && IsHolder(owner)) {
            _removeHolder(owner);
        }
    }

    /// @dev Restricts function to the Speg owner.
    modifier onlySpegOwner(uint spegId) {
        if (!_owns[msg.sender][spegId]) revert NotSpegOwner();
        _;
    }
    /// @dev Ensures index is valid for the caller's Speg list.
    modifier onlyMySpegIndex(uint index) {
        if (index >= _counts[msg.sender]) revert SpegIndexOutOfRange();
        _;
    }

    /// @dev Sets the random seed provider.
    /// @param newRandomSeedProvider Contract implementing IRandomSeedProvider
    function _setRandomSeedProvider(address newRandomSeedProvider) internal {
        randomSeedProvider = IRandomSeedProvider(newRandomSeedProvider);
    }

    /// @dev Creates a random generator state struct.
    function createRandom() internal view returns (Random memory) {
        return Random(randomSeedProvider.randomSeed(), 0);
    }

    /// @dev Sets the image parameters provider.
    /// @param imageParamsProvider Contract implementing IImageParams
    function _setImageParamsProvider(address imageParamsProvider) internal {
        imageParams = IImageParams(imageParamsProvider);
    }

    /// @dev Returns true with probability prob% (0..100).
    function _chance(
        uint prob,
        Random memory random
    ) internal pure returns (bool) {
        return (random.next() % 100) < prob;
    }

    /// @dev Picks id in 1..count (0 if count == 0).
    function _pickId(
        uint count,
        Random memory random
    ) internal pure returns (uint8) {
        if (count == 0) return 0;
        return uint8((random.next() % count) + 1);
    }

    /// @dev Picks a color index in 0..(max-1).
    function _pickColor(
        uint8 max,
        Random memory random
    ) internal pure returns (uint8) {
        if (max == 0) return 0;
        return uint8(random.next() % max);
    }

    function IsHolder(address owner) public view returns (bool) {
        return _holderListNumbers[owner] > 0;
    }

    function SpegsTotalCount() external view returns (uint) {
        return _spegsTotalCount;
    }

    function HoldersCount() external view returns (uint) {
        return _holdersCount;
    }

    function OwnerSpegsCount(address owner) public view returns (uint) {
        return _counts[owner];
    }

    function OwnerSpeg(
        address owner,
        uint index
    ) external view returns (SpegSeedData memory) {
        if (index >= _counts[owner]) revert SpegIndexOutOfRange();
        uint256 id = _ownedSpegs[owner][index];
        return SpegSeedData({id: id, seed: _spegs[id]});
    }

    function OwnerSpegIndex(
        address owner,
        uint spegId
    ) external view returns (uint index) {
        if (!_owns[owner][spegId]) revert NotSpegOwner();
        return _ownedSpegsIndexes[owner][spegId];
    }

    function OwnerOwns(
        address owner,
        uint spegId
    ) external view returns (bool) {
        return _owns[owner][spegId];
    }

    function Holder(uint index) external view returns (address) {
        return _holderList[index];
    }

    function HolderNumber(address owner) external view returns (uint) {
        return _holderListNumbers[owner];
    }

    /// @notice returns a page of speg IDs and seeds for a given owner
    /// @param owner owner address
    /// @param page zero-based page index
    /// @param pageSize number of items per page
    function OwnerSpegsPage(
        address owner,
        uint page,
        uint pageSize
    ) external view override returns (SpegSeedData[] memory spegs) {
        uint count = _counts[owner];
        if (pageSize == 0) return new SpegSeedData[](0);

        uint start = page * pageSize;
        if (start >= count) return new SpegSeedData[](0);

        uint end = start + pageSize;
        if (end > count) end = count;

        uint len = end - start;
        spegs = new SpegSeedData[](len);
        for (uint i = 0; i < len; i++) {
            uint idx = start + i;
            uint256 inscId = _ownedSpegs[owner][idx];
            spegs[i] = SpegSeedData({id: inscId, seed: _spegs[inscId]});
        }
    }

    /// @dev Reorders caller's Speg: spegId goes to newIndex, others shift.
    function ReorderSpeg(
        uint spegId,
        uint newIndex
    ) external override onlySpegOwner(spegId) onlyMySpegIndex(newIndex) {
        uint currentIndex = _ownedSpegsIndexes[msg.sender][spegId];
        if (newIndex == currentIndex) return;

        // take out element
        uint256 id = _ownedSpegs[msg.sender][currentIndex];

        // shift based on direction
        if (newIndex < currentIndex) {
            // shift right: [newIndex .. currentIndex-1] -> +1
            for (uint i = currentIndex; i > newIndex; i--) {
                _ownedSpegs[msg.sender][i] = _ownedSpegs[msg.sender][i - 1];
                _ownedSpegsIndexes[msg.sender][
                    _ownedSpegs[msg.sender][i]
                ] = i;
            }
        } else {
            // newIndex > currentIndex: shift left: [currentIndex+1 .. newIndex] -> -1
            for (uint i = currentIndex; i < newIndex; i++) {
                _ownedSpegs[msg.sender][i] = _ownedSpegs[msg.sender][i + 1];
                _ownedSpegsIndexes[msg.sender][
                    _ownedSpegs[msg.sender][i]
                ] = i;
            }
        }

        // place element into new slot
        _ownedSpegs[msg.sender][newIndex] = id;
        _ownedSpegsIndexes[msg.sender][id] = newIndex;
    }

    /// @dev Swaps spegId with the element at newIndex without shifting (gas-optimized).
    function ReorderSpegPair(
        uint spegId,
        uint newIndex
    ) external override onlySpegOwner(spegId) onlyMySpegIndex(newIndex) {
        uint currentIndex = _ownedSpegsIndexes[msg.sender][spegId];
        if (newIndex == currentIndex) return;

        uint256 otherId = _ownedSpegs[msg.sender][newIndex];

        // swap in array
        _ownedSpegs[msg.sender][newIndex] = spegId;
        _ownedSpegs[msg.sender][currentIndex] = otherId;

        // update indices
        _ownedSpegsIndexes[msg.sender][spegId] = newIndex;
        _ownedSpegsIndexes[msg.sender][otherId] = currentIndex;
    }

    /// @notice Creates a new Speg for the owner.
    /// @param owner Owner address
    /// @param seed Encoded Speg value
    function _mintSpeg(address owner, uint256 seed) internal {
        SpegSeedData memory seedData = _createSpeg(owner, seed);
        emit OnSpegMinted(owner, seedData.id);
    }

    /// @notice Creates a new Speg for the owner.
    /// @param owner Owner address
    function _mintSpeg(address owner, Random memory random) internal {
        _mintSpeg(owner, _nextSpeg(random));
    }

    function _createSpeg(
        address owner,
        uint256 seed
    ) private returns (SpegSeedData memory seedData) {
        uint spegId = ++_spegsTotalCount;
        _spegs[spegId] = seed;
        _insertExistingSpegToOwner(owner, spegId);
        return SpegSeedData({id: spegId, seed: seed});
    }

    /// @notice Generates a random Speg.
    /// @param random Generator state struct
    function _nextSpeg(
        Random memory random
    ) internal view returns (uint256 seed) {
        // get aggregated parameters (element counts and palette sizes)
        ImageParams memory p = imageParams.getImageParams();

        SpegMetadata memory s;

        // background (100%) — index in 0..backgroundColorsCount-1
        s.backGroundColor = p.backgroundColorsCount == 0
            ? 0
            : uint8(random.next() % p.backgroundColorsCount);

        // body (100%) — one stable Shiba silhouette.
        s.body = _pickId(p.bodyCount, random);
        if (s.body > 0) {
            s.bodyColor = _pickColor(p.colorsCount, random);
        }

        // fixed cream Shiba markings: muzzle, chest, tail curl and paws.
        s.hair = _pickId(p.hairCount, random);
        if (s.hair > 0) {
            s.hairColor = _pickColor(p.colorsCount, random);
        }

        // eyes/nose (100%) — minimal dark pixels so the silhouette stays clean.
        s.eyes = _pickId(p.eyesCount, random);
        if (s.eyes > 0) {
            s.eyesColor = _pickColor(p.colorsCount, random);
        }

        // optional bandana only. Geometry stays the same, color changes.
        if (_chance(65, random)) {
            s.accessories = _pickId(p.accessoriesCount, random);
        }
        if (s.accessories > 0) {
            s.accessoriesColor = _pickColor(p.colorsCount, random);
        }

        // encode struct into uint256
        seed = SpegMetadataLibrary.encode(s);
        return seed;
    }

    /// @notice Removes a Speg from the owner.
    /// @param owner Owner address
    /// @param spegId Speg ID
    function _burnSpeg(
        address owner,
        uint spegId
    ) internal returns (uint256 seed) {
        uint256 deletedSeed = _deleteSpeg(owner, spegId);
        emit OnSpegBurned(owner, spegId);
        return deletedSeed;
    }

    function _deleteSpeg(
        address owner,
        uint spegId
    ) internal returns (uint256 seed) {
        // remove ownership and delete from owner's list
        _removeSpegFromOwner(owner, spegId);

        // delete seed
        seed = _spegs[spegId];
        delete _spegs[spegId];

        return seed;
    }

    /// @notice Transfers a Speg from one owner to another.
    /// @param from Sender address
    /// @param to Recipient address
    /// @param spegId Speg ID
    function _transferSpeg(address from, address to, uint spegId) internal {
        // remove spegId from sender list, keep seed
        _removeSpegFromOwner(from, spegId);
        // insert same spegId into receiver list (ID preserved)
        _insertExistingSpegToOwner(to, spegId);
        emit OnSpegTransfer(from, to, spegId);
    }

    /// @notice Removes holder from the holder list.
    /// @param owner Owner address
    function _removeHolder(address owner) internal {
        uint idx = _holderListNumbers[owner] - 1;
        uint lastIdx = _holdersCount - 1;

        if (idx != lastIdx) {
            address lastHolder = _holderList[lastIdx];
            _holderList[idx] = lastHolder;
            _holderListNumbers[lastHolder] = idx + 1;
        }

        delete _holderList[lastIdx];
        delete _holderListNumbers[owner];
        _holdersCount--;
    }

    function transferSpeg(
        address to,
        uint spegId
    ) external override onlySpegOwner(spegId) {
        _transferSpeg(msg.sender, to, spegId);
        _afterSpegTransferred(msg.sender, to, spegId);
    }

    function transferSpegsList(
        address to,
        uint[] calldata spegIds
    ) external override {
        uint len = spegIds.length;
        if (len == 0) return;

        for (uint i = 0; i < len; ++i) {
            if (!_owns[msg.sender][spegIds[i]]) revert NotSpegOwner();
            _transferSpeg(msg.sender, to, spegIds[i]);
        }

        _afterSpegsListTransferred(msg.sender, to, spegIds);
    }

    function _afterSpegTransferred(
        address from,
        address to,
        uint spegId
    ) internal virtual {}

    function _afterSpegsListTransferred(
        address from,
        address to,
        uint[] calldata spegIds
    ) internal virtual {}
}



// ============================================================
// FILE: svg_generation/IImageParams.sol
// ============================================================
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @dev Generation parameters (element counts and palette sizes).
struct ImageParams {
    // palette sizes
    uint8 colorsCount; // full color palette
    uint8 backgroundColorsCount; // background palette

    // element counts per layer
    uint accessoriesCount;
    uint bodyCount;
    uint eyesCount;
    uint hairCount;
    uint hornCount;
    uint legsFrontCount;
    uint legsBackCount;
    uint tailCount;
    uint groundCount;
    uint wingsCount;
}

interface IImageParams {
    /// @dev Returns aggregated parameters for seed/Speg generation.
    function getImageParams() external view returns (ImageParams memory);
}





// ============================================================
// FILE: svg_generation/SpegMetadata.sol
// ============================================================
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @dev Metadata structure for Speg.
/// If a value is 0, the item is absent in Speg.
struct SpegMetadata {
    uint8 backGroundColor; // background color (can be 0)
    uint8 body;
    uint8 eyes;
    uint8 hair;
    uint8 horn;
    uint8 legsBack;
    uint8 legsFront;
    uint8 wings;
    uint8 tail;
    uint8 accessories;
    uint8 ground;
    uint8 bodyColor; // body color index (legs and wings use the same color)
    uint8 eyesColor;
    uint8 hairColor;
    uint8 hornColor;
    uint8 groundColor;
    uint8 accessoriesColor;
    uint8 tailColor;
}

/// @dev Library for encoding/decoding SpegMetadata into uint256.
/// Each item is omitted if its value is 0.
/// 1 byte  - background color (can be 0)
/// 2 byte  - horn
/// 3 byte  - accessories
/// 4 byte  - hair
/// 5 byte  - wings
/// 6 byte  - tail
/// 7 byte  - front legs
/// 8 byte  - back legs
/// 9 byte  - eyes
/// 10 byte - body
/// 11 byte - ground
/// 12 byte - body color (legs and wings use the same color)
/// 13 byte - eyes color
/// 14 byte - hair color
/// 15 byte - horn color
/// 16 byte - ground color
/// 17 byte - accessories color
/// 18 byte - tail color
library SpegMetadataLibrary {
    /// @dev Encodes SpegMetadata into uint256.
    function encode(SpegMetadata memory seed) internal pure returns (uint256 result) {
        result |= uint256(seed.backGroundColor) << 0;
        result |= uint256(seed.horn) << 8;
        result |= uint256(seed.accessories) << 16;
        result |= uint256(seed.hair) << 24;
        result |= uint256(seed.wings) << 32;
        result |= uint256(seed.tail) << 40;
        result |= uint256(seed.legsFront) << 48;
        result |= uint256(seed.legsBack) << 56;
        result |= uint256(seed.eyes) << 64;
        result |= uint256(seed.body) << 72;
        result |= uint256(seed.ground) << 80;
        result |= uint256(seed.bodyColor) << 88;
        result |= uint256(seed.eyesColor) << 96;
        result |= uint256(seed.hairColor) << 104;
        result |= uint256(seed.hornColor) << 112;
        result |= uint256(seed.groundColor) << 120;
        result |= uint256(seed.accessoriesColor) << 128;
        result |= uint256(seed.tailColor) << 136;
    }

    /// @dev Decodes uint256 into SpegMetadata.
    function decode(uint256 seed) internal pure returns (SpegMetadata memory) {
        return
            SpegMetadata({
                backGroundColor: uint8(seed & 0xFF),
                body: uint8((seed >> 72) & 0xFF),
                eyes: uint8((seed >> 64) & 0xFF),
                hair: uint8((seed >> 24) & 0xFF),
                horn: uint8((seed >> 8) & 0xFF),
                legsBack: uint8((seed >> 56) & 0xFF),
                legsFront: uint8((seed >> 48) & 0xFF),
                wings: uint8((seed >> 32) & 0xFF),
                tail: uint8((seed >> 40) & 0xFF),
                accessories: uint8((seed >> 16) & 0xFF),
                ground: uint8((seed >> 80) & 0xFF),
                bodyColor: uint8((seed >> 88) & 0xFF),
                eyesColor: uint8((seed >> 96) & 0xFF),
                hairColor: uint8((seed >> 104) & 0xFF),
                hornColor: uint8((seed >> 112) & 0xFF),
                groundColor: uint8((seed >> 120) & 0xFF),
                accessoriesColor: uint8((seed >> 128) & 0xFF),
                tailColor: uint8((seed >> 136) & 0xFF)
            });
    }
}



// ============================================================
// FILE: token/IStartableToken.sol
// ============================================================
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @dev Interface for a token with a start action.
interface IStartableToken {
    /// @notice Sets the liquidity pool address and enables buying.
    function start(address newPool) external;
    /// @notice Checks whether the token is started.
    function isStarted() external view returns (bool);
}


// ============================================================
// FILE: token/SpegToken.sol
// ============================================================
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "../spegs/Speg.sol";
import {ERC20} from "solady/src/tokens/ERC20.sol";
import {Ownable} from "solady/src/auth/Ownable.sol";
import {IStartableToken} from "./IStartableToken.sol";

/// @title SpegToken
/// @notice ERC20 token that syncs Speg with balances, excluding the liquidity pool address.
/// - Mints Spegs on transfers from the pool
/// - Burns Spegs when sending to the pool or zero address
/// - Transfers Spegs 1:1 on user-to-user transfers
/// All operations use UNIT_PER_SPEG (tokens per Speg) to avoid excessive minting.
contract SpegToken is Speg, ERC20, Ownable, IStartableToken {
    error AddressCanNotReceiveSpeg();

    uint256 public constant UNIT_PER_SPEG = 1e18; // tokens per Speg
    uint256 public constant INITIAL_SUPPLY = 10_000e18; // initial supply to owner

    // max buy configuration
    uint256 constant MAX_BUY_PRECISION = 100000;
    uint256 public immutable startMaxBuyBps;
    uint256 public immutable addMaxBuyBpsPerSec;
    uint256 immutable _startMaxBuyCount;
    uint256 immutable _addMaxBuyPercentPerSec;

    address immutable _notMintableAccount; // deployer cannot mint Spegs to prevent abuse
    uint256 _startTime;
    address public hook;

    // settings
    address public pool; // excluded address (liquidity pool)

    // constructors
    constructor(
        address owner_,
        uint256 startMaxBuyBps_,
        uint256 addMaxBuyBpsPerSec_
    ) {
        require(startMaxBuyBps_ <= MAX_BUY_PRECISION, "bad start max buy");
        require(
            addMaxBuyBpsPerSec_ <= MAX_BUY_PRECISION,
            "bad max buy increase"
        );
        startMaxBuyBps = startMaxBuyBps_;
        addMaxBuyBpsPerSec = addMaxBuyBpsPerSec_;
        _startMaxBuyCount =
            (INITIAL_SUPPLY * startMaxBuyBps_) /
            MAX_BUY_PRECISION;
        _addMaxBuyPercentPerSec = addMaxBuyBpsPerSec_;
        _initializeOwner(owner_);
        _mint(owner_, INITIAL_SUPPLY);
        _notMintableAccount = owner_;
    }

    modifier canReceiveSpegs(address addr) {
        if (!_canReceiveSpegs(addr)) revert AddressCanNotReceiveSpeg();
        _;
    }

    /// @notice Ensures the call is made only by the Uniswap v4 hook.
    modifier onlyHook() {
        require(msg.sender == hook, "only for hook");
        _;
    }

    // Name/symbol are static like in TestToken.
    function name() public pure override returns (string memory) {
        return "ShibaPeg";
    }

    function symbol() public pure override returns (string memory) {
        return "sPEG";
    }

    /// @notice Sets the liquidity pool address and enables buying.
    function start(address newPool) external onlyHook {
        pool = newPool;
        _startTime = block.timestamp;
    }

    function isStarted() public view returns (bool) {
        return pool != address(0);
    }

    function maxBuy() public view returns (uint256) {
        if (!isStarted()) return 0;
        uint256 count = _startMaxBuyCount +
            (INITIAL_SUPPLY *
                (block.timestamp - _startTime) *
                _addMaxBuyPercentPerSec) /
            MAX_BUY_PRECISION;
        if (count > INITIAL_SUPPLY) count = INITIAL_SUPPLY;
        return count;
    }

    /// @notice Sets the Uniswap v4 hook address.
    function setHook(address newHook) external onlyOwner {
        hook = newHook;
    }

    /// @dev Sets the image parameters provider.
    /// @param imageParamsProvider Contract implementing IImageParams
    function setImageParamsProvider(
        address imageParamsProvider
    ) public onlyOwner {
        _setImageParamsProvider(imageParamsProvider);
    }

    /// @dev Sets the random seed provider.
    /// @param randomSeedProvider Contract implementing IRandomSeed
    function setRandomSeedProvider(
        address randomSeedProvider
    ) public onlyOwner {
        _setRandomSeedProvider(randomSeedProvider);
    }

    // methods
    /// @dev Reacts to token transfers and syncs Speg.
    function _afterTokenTransfer(
        address from,
        address to,
        uint256 amount
    ) internal override {
        super._afterTokenTransfer(from, to, amount);
        if (pool == address(0)) return;
        _onTokenTransfer(from, to, amount, createRandom());
    }

    // ----- internals -----
    function _onTokenTransfer(
        address from,
        address to,
        uint256 amount,
        Random memory random
    ) internal {
        // If pool is not set yet, do not sync (e.g. during initial mint).
        if (pool == address(0)) return;

        // pool -> user: mint Spegs
        if (from == pool && to != address(0)) {
            // deployer will not have hooks to prevent the abuse
            if (_notMintableAccount == to) return;
            require(isStarted(), "not started");
            // max buy limit (grows over time)
            require(amount <= maxBuy(), "buy limit");
            _mintSpegs(to, amount / UNIT_PER_SPEG, random);
            return;
        }

        // determine how many Spegs to remove from sender
        uint256 from_max_allowed = balanceOf(from) / UNIT_PER_SPEG;
        uint256 from_count = this.OwnerSpegsCount(from);
        uint256 from_remove_cnount = from_count > from_max_allowed
            ? from_count - from_max_allowed
            : 0;

        // determine how many Spegs the receiver can accept
        uint256 to_max_allowed = balanceOf(to) / UNIT_PER_SPEG;
        uint256 to_count = this.OwnerSpegsCount(to);
        uint256 to_receive_allowed = to_count < to_max_allowed
            ? to_max_allowed - to_count
            : 0;

        // if no Spegs to move, do nothing
        if (from_remove_cnount == 0) return;

        // if receiver cannot receive Spegs
        if (!_canReceiveSpegs(to)) {
            to_receive_allowed = 0;
        }

        // user -> user: move Spegs
        uint256 move_qty = from_remove_cnount < to_receive_allowed
            ? from_remove_cnount
            : to_receive_allowed;
        if (move_qty > 0) _moveSpegs(from, to, move_qty);

        // burn remaining Spegs from sender
        _burnSpegs(from, from_remove_cnount - move_qty);
    }

    function _mintSpegs(
        address user,
        uint256 qty,
        Random memory random
    ) internal {
        for (uint256 i = 0; i < qty; i++) {
            _mintSpeg(user, random);
        }
    }

    function _burnSpegs(address user, uint256 qty) internal {
        for (uint256 i = 0; i < qty; i++) {
            uint count = this.OwnerSpegsCount(user);
            if (count == 0) break; // nothing to burn
            uint lastIdx = count - 1;
            uint spegId = this.OwnerSpeg(user, lastIdx).id;
            _burnSpeg(user, spegId);
        }
    }

    function _moveSpegs(
        address from,
        address to,
        uint256 qty
    ) internal canReceiveSpegs(to) {
        for (uint256 i = 0; i < qty; i++) {
            uint count = this.OwnerSpegsCount(from);
            if (count == 0) break; // nothing to move
            uint lastIdx = count - 1;
            uint spegId = this.OwnerSpeg(from, lastIdx).id;
            _transferSpeg(from, to, spegId);
        }
    }

    function _canReceiveSpegs(address addr) internal view returns (bool) {
        return addr != pool && addr != address(0);
    }

    function _afterSpegTransferred(
        address from,
        address to,
        uint spegId
    ) internal override {
        _transfer(from, to, UNIT_PER_SPEG);
    }

    function _afterSpegsListTransferred(
        address from,
        address to,
        uint[] calldata spegIds
    ) internal override {
        _transfer(from, to, UNIT_PER_SPEG * spegIds.length);
    }
}

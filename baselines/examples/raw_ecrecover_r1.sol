// SPDX-License-Identifier: MIT
// Deliberate R1 violation: ecrecover on a raw struct hash, no EIP-712 domain separator at all.
pragma solidity ^0.8.20;

contract RawEcrecoverNoDomain {
    mapping(address => uint256) public nonces;
    mapping(address => mapping(address => uint256)) public allowance;

    function permit(address owner, address spender, uint256 value, uint256 deadline,
                    uint8 v, bytes32 r, bytes32 s) external {
        require(block.timestamp <= deadline, "expired");
        bytes32 hash = keccak256(abi.encode(owner, spender, value, nonces[owner]++, deadline));
        require(ecrecover(hash, v, r, s) == owner, "bad signature");
        allowance[owner][spender] = value;
    }
}

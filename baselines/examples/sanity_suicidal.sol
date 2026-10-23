// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
contract Suicidal {
    function kill() public {
        selfdestruct(payable(msg.sender));
    }
}

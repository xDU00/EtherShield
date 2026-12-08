// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title EtherBankFixed
/// @author Hilmi Ouelhazi (EtherShield, pair 1)
/// @notice Corrected EtherBank. Same interface, same behaviour for honest users.
/// @dev FIX: checks-effects-interactions. The balance is set to zero BEFORE the
///      external call, so a re-entrant withdraw() reads zero and reverts on the
///      "nothing to withdraw" check. No external library is needed for the
///      single-function case; CEI alone closes it.
contract EtherBankFixed {
    mapping(address => uint256) public balances;

    event Deposited(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);

    function deposit() external payable {
        require(msg.value > 0, "zero deposit");
        balances[msg.sender] += msg.value;
        emit Deposited(msg.sender, msg.value);
    }

    function withdraw() external {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "nothing to withdraw");

        // EFFECT first: state is updated before any external interaction.
        balances[msg.sender] = 0;

        // INTERACTION last: a re-entrant call now sees balance 0 and reverts.
        (bool ok, ) = msg.sender.call{value: amount}("");
        require(ok, "transfer failed");

        emit Withdrawn(msg.sender, amount);
    }

    function totalAssets() external view returns (uint256) {
        return address(this).balance;
    }
}

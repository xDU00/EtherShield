// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title EtherBank (VULNERABLE)
/// @author Hilmi Ouelhazi (EtherShield, pair 1)
/// @notice A simple ETH bank: users deposit ETH and withdraw their full balance.
/// @dev VULNERABILITY: single-function reentrancy (SWC-107).
///      withdraw() sends ETH to the caller BEFORE it sets the caller's balance to zero.
///      A contract caller can call withdraw() again from its receive() function and
///      is paid again, because its balance is still the old value.
///      For lab use on a local network (Remix VM) only.
contract EtherBank {
    mapping(address => uint256) public balances;

    event Deposited(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);

    /// @notice Deposit ETH into your account.
    function deposit() external payable {
        require(msg.value > 0, "zero deposit");
        balances[msg.sender] += msg.value;
        emit Deposited(msg.sender, msg.value);
    }

    /// @notice Withdraw your whole balance.
    function withdraw() external {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "nothing to withdraw");

        // BUG: interaction (external call) happens before the effect (state update).
        // Control passes to msg.sender here while balances[msg.sender] is still `amount`.
        (bool ok, ) = msg.sender.call{value: amount}("");
        require(ok, "transfer failed");

        // Too late: a re-entrant call has already been paid again.
        balances[msg.sender] = 0;
        emit Withdrawn(msg.sender, amount);
    }

    /// @notice ETH actually held by the bank.
    function totalAssets() external view returns (uint256) {
        return address(this).balance;
    }
}

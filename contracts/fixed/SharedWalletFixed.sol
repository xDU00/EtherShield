// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @title SharedWalletFixed
/// @author Hilmi Ouelhazi (EtherShield, pair 1)
/// @notice Corrected SharedWallet. Same interface, same behaviour for honest users.
/// @dev FIX: two layers, because the bug is cross-function.
///      1. checks-effects-interactions in withdraw(): the balance is zeroed before
///         the external call, so the stale-read double spend is gone.
///      2. OpenZeppelin ReentrancyGuard (nonReentrant) on BOTH withdraw() and
///         transfer(). A shared lock is what actually stops cross-function reentrancy:
///         while withdraw() holds the lock, a re-entrant transfer() reverts. CEI on
///         withdraw() alone would not protect a future function that reads balances.
contract SharedWalletFixed is ReentrancyGuard {
    mapping(address => uint256) public balances;

    event Deposited(address indexed user, uint256 amount);
    event Transferred(address indexed from, address indexed to, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);

    function deposit() external payable {
        require(msg.value > 0, "zero deposit");
        balances[msg.sender] += msg.value;
        emit Deposited(msg.sender, msg.value);
    }

    function transfer(address to, uint256 amount) external nonReentrant {
        require(to != address(0), "zero address");
        require(balances[msg.sender] >= amount, "insufficient balance");
        balances[msg.sender] -= amount;
        balances[to] += amount;
        emit Transferred(msg.sender, to, amount);
    }

    function withdraw() external nonReentrant {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "nothing to withdraw");

        // EFFECT before INTERACTION.
        balances[msg.sender] = 0;

        // The nonReentrant lock is held across this call, so a re-entrant
        // transfer() or withdraw() reverts.
        (bool ok, ) = msg.sender.call{value: amount}("");
        require(ok, "transfer failed");

        emit Withdrawn(msg.sender, amount);
    }

    function totalAssets() external view returns (uint256) {
        return address(this).balance;
    }
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title SharedWallet (VULNERABLE)
/// @author Hilmi Ouelhazi (EtherShield, pair 1)
/// @notice An ETH wallet with internal transfers: users deposit, move balance to
///         other users inside the wallet, and withdraw.
/// @dev VULNERABILITY: cross-function reentrancy (SWC-107).
///      withdraw() sends ETH before it zeroes the caller's balance. During that call
///      the caller re-enters a DIFFERENT function, transfer(), which reads the same
///      stale balance and moves it to another address. The balance is then spent twice:
///      once as ETH sent out, once as internal credit that can be withdrawn later.
///      Guarding withdraw() alone would not stop this; both functions share state.
///      For lab use on a local network (Remix VM) only.
contract SharedWallet {
    mapping(address => uint256) public balances;

    event Deposited(address indexed user, uint256 amount);
    event Transferred(address indexed from, address indexed to, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);

    /// @notice Deposit ETH into your account.
    function deposit() external payable {
        require(msg.value > 0, "zero deposit");
        balances[msg.sender] += msg.value;
        emit Deposited(msg.sender, msg.value);
    }

    /// @notice Move part of your balance to another account inside the wallet.
    /// @dev This function is correct on its own (checks, then effects, no external call).
    ///      It becomes exploitable because withdraw() lets it run on stale state.
    function transfer(address to, uint256 amount) external {
        require(to != address(0), "zero address");
        require(balances[msg.sender] >= amount, "insufficient balance");
        balances[msg.sender] -= amount;
        balances[to] += amount;
        emit Transferred(msg.sender, to, amount);
    }

    /// @notice Withdraw your whole balance.
    function withdraw() external {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "nothing to withdraw");

        // BUG: external call before the balance is cleared.
        (bool ok, ) = msg.sender.call{value: amount}("");
        require(ok, "transfer failed");

        // If the caller called transfer() during the call above, the credit it moved
        // away is not taken back here: this line only clears what is left.
        balances[msg.sender] = 0;
        emit Withdrawn(msg.sender, amount);
    }

    /// @notice ETH actually held by the wallet.
    function totalAssets() external view returns (uint256) {
        return address(this).balance;
    }
}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "remix_tests.sol";
import "../contracts/fixed/SharedWalletFixed.sol";
import "../contracts/attackers/SharedWalletAttacker.sol";

/// @title Non-regression tests for SharedWalletFixed
/// @author Hilmi Ouelhazi (EtherShield, pair 1)
/// @notice Reruns the two cross-function attacks against the fixed contract (both must
///         fail) and checks honest deposit/transfer/withdraw still work.
contract SharedWalletFixedTest {
    SharedWalletFixed wallet;
    SharedWalletAttacker attacker;

    receive() external payable {}

    function beforeEach() public {
        wallet = new SharedWalletFixed();
        attacker = new SharedWalletAttacker(address(wallet));
    }

    /// @notice Honest flow unchanged: deposit, internal transfer, withdraw remainder.
    /// #value: 2000000000000000000
    function test1_honestFlow() public payable {
        address bob = address(0xB0B);
        bank_deposit(2 ether);
        Assert.equal(wallet.balances(address(this)), 2 ether, "deposit credited");

        wallet.transfer(bob, 1 ether);
        Assert.equal(wallet.balances(address(this)), 1 ether, "sender debited");
        Assert.equal(wallet.balances(bob), 1 ether, "recipient credited");

        wallet.withdraw();
        Assert.equal(wallet.balances(address(this)), 0, "remaining balance withdrawn");
    }

    function bank_deposit(uint256 amount) internal {
        wallet.deposit{value: amount}();
    }

    /// @notice Attack 1 now fails: the re-entrant transfer hits the reentrancy guard
    ///         (and the zeroed balance), so the double spend reverts.
    /// #value: 3000000000000000000
    function test2_doubleSpendReverts() public payable {
        wallet.deposit{value: 2 ether}();

        try attacker.attackDoubleSpend{value: 1 ether}() {
            Assert.ok(false, "double spend should revert on the fixed contract");
        } catch {
            Assert.ok(true, "cross-function reentrancy blocked");
        }
        Assert.equal(wallet.totalAssets(), 2 ether, "honest funds safe");
    }

    /// @notice Attack 2 (ping-pong drain) also fails.
    /// #value: 4000000000000000000
    function test3_drainReverts() public payable {
        wallet.deposit{value: 3 ether}();

        try attacker.attackDrain{value: 1 ether}() {
            Assert.ok(false, "drain should revert on the fixed contract");
        } catch {
            Assert.ok(true, "cross-function reentrancy blocked");
        }
        Assert.equal(wallet.totalAssets(), 3 ether, "wallet not drained");
    }
}

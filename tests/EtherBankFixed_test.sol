// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "remix_tests.sol";
import "../contracts/fixed/EtherBankFixed.sol";
import "../contracts/attackers/EtherBankAttacker.sol";

/// @title Non-regression tests for EtherBankFixed
/// @author Hilmi Ouelhazi (EtherShield, pair 1)
/// @notice Reruns the two EtherBank attacks against the fixed contract (both must
///         fail) and checks honest deposit/withdraw still work.
contract EtherBankFixedTest {
    EtherBankFixed bank;
    EtherBankAttacker attacker;

    receive() external payable {}

    function beforeEach() public {
        bank = new EtherBankFixed();
        attacker = new EtherBankAttacker(address(bank));
    }

    /// @notice Honest flow unchanged: deposit then withdraw the full balance.
    /// #value: 1000000000000000000
    function test1_honestDepositWithdraw() public payable {
        uint256 before = address(this).balance;
        bank.deposit{value: 1 ether}();
        Assert.equal(bank.balances(address(this)), 1 ether, "deposit credited");

        bank.withdraw();
        Assert.equal(bank.balances(address(this)), 0, "balance cleared after withdraw");
        Assert.equal(address(this).balance, before, "honest user got all funds back");
    }

    /// @notice Attack 1 now fails: the re-entrant withdraw reads a zeroed balance, so
    ///         the whole drain reverts and the honest 3 ETH is untouched.
    /// #value: 4000000000000000000
    function test2_drainReverts() public payable {
        bank.deposit{value: 3 ether}();

        try attacker.attackDrain{value: 1 ether}() {
            Assert.ok(false, "drain should revert on the fixed contract");
        } catch {
            Assert.ok(true, "reentrancy blocked");
        }
        Assert.equal(bank.totalAssets(), 3 ether, "honest funds safe");
        Assert.equal(bank.balances(address(this)), 3 ether, "honest balance intact");
    }

    /// @notice Attack 2 (single re-entry) also fails: no stealth insolvency.
    /// #value: 3000000000000000000
    function test3_stealthReverts() public payable {
        bank.deposit{value: 2 ether}();

        try attacker.attackStealth{value: 1 ether}() {
            Assert.ok(false, "stealth attack should revert on the fixed contract");
        } catch {
            Assert.ok(true, "reentrancy blocked");
        }
        Assert.equal(bank.totalAssets(), 2 ether, "bank still solvent");
    }
}

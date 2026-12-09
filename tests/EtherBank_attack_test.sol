// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "remix_tests.sol";
import "../contracts/vulnerable/EtherBank.sol";
import "../contracts/attackers/EtherBankAttacker.sol";

/// @title Exploit tests for EtherBank (single-function reentrancy)
/// @author Hilmi Ouelhazi (EtherShield, pair 1)
/// @notice Two attacks, each proving the bug is exploitable on the vulnerable bank.
///         The test contract plays the honest user (deposits, then is robbed).
contract EtherBankAttackTest {
    EtherBank bank;
    EtherBankAttacker attacker;

    // Accept ETH: this contract is the honest depositor.
    receive() external payable {}

    function beforeEach() public {
        bank = new EtherBank();
        attacker = new EtherBankAttacker(address(bank));
    }

    /// @notice Attack 1 - full drain. Honest user puts in 3 ETH, attacker stakes 1 ETH
    ///         and re-enters until the bank is empty, walking away with all 4 ETH.
    /// #value: 4000000000000000000
    function test1_drainStealsHonestFunds() public payable {
        bank.deposit{value: 3 ether}();                 // honest deposit
        Assert.equal(bank.totalAssets(), 3 ether, "setup: bank holds 3 ETH");

        attacker.attackDrain{value: 1 ether}();         // stake 1 ETH, drain the rest

        Assert.equal(bank.totalAssets(), 0, "bank fully drained");
        Assert.equal(
            address(attacker).balance,
            4 ether,
            "attacker took its 1 ETH stake plus the 3 ETH honest deposit"
        );
    }

    /// @notice Attack 2 - stealth insolvency. Attacker re-enters exactly once, taking
    ///         2x its stake. The bank still holds ETH and looks healthy, but it now
    ///         owes the honest user more than it holds: the honest withdraw reverts.
    /// #value: 3000000000000000000
    function test2_stealthLeavesBankInsolvent() public payable {
        bank.deposit{value: 2 ether}();                 // honest user: credited 2 ETH
        attacker.attackStealth{value: 1 ether}();       // stake 1, re-enter once -> takes 2

        // Attacker deposited 1 ETH but pulled out 2 ETH.
        Assert.equal(address(attacker).balance, 2 ether, "attacker doubled its stake");
        // Bank holds 1 ETH but still owes the honest user 2 ETH.
        Assert.equal(bank.totalAssets(), 1 ether, "bank left holding only 1 ETH");
        Assert.equal(bank.balances(address(this)), 2 ether, "but still owes honest user 2 ETH");

        try bank.withdraw() {
            Assert.ok(false, "honest withdraw should fail: bank is insolvent");
        } catch {
            Assert.ok(true, "honest user is locked out - funds effectively stolen");
        }
    }
}

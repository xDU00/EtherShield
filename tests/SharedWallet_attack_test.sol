// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "remix_tests.sol";
import "../contracts/vulnerable/SharedWallet.sol";
import "../contracts/attackers/SharedWalletAttacker.sol";

/// @title Exploit tests for SharedWallet (cross-function reentrancy)
/// @author Hilmi Ouelhazi (EtherShield, pair 1)
/// @notice Two attacks. Both re-enter transfer() from inside withdraw(), proving the
///         bug spans two functions: a guard on withdraw() alone would not stop it.
contract SharedWalletAttackTest {
    SharedWallet wallet;
    SharedWalletAttacker attacker;

    receive() external payable {}

    function beforeEach() public {
        wallet = new SharedWallet();
        attacker = new SharedWalletAttacker(address(wallet));
    }

    /// @notice Attack 1 - double spend. Attacker deposits 1 ETH and withdraws 2 ETH by
    ///         moving its stale balance to an accomplice mid-withdraw. The extra ETH is
    ///         paid out of the honest user's deposit.
    /// #value: 3000000000000000000
    function test1_crossFunctionDoubleSpend() public payable {
        wallet.deposit{value: 2 ether}();               // honest user funds the wallet
        uint256 before = address(attacker).balance;

        attacker.attackDoubleSpend{value: 1 ether}();   // 1 in, 2 out

        Assert.equal(
            address(attacker).balance - before,
            2 ether,
            "attacker netted 2 ETH from a 1 ETH stake"
        );
        Assert.equal(wallet.totalAssets(), 1 ether, "1 ETH of honest money already gone");
    }

    /// @notice Attack 2 - ping-pong drain. Attacker and accomplice bounce one balance
    ///         between them, withdrawing a stake each round, until every honest deposit
    ///         is gone.
    /// #value: 4000000000000000000
    function test2_pingPongDrain() public payable {
        wallet.deposit{value: 3 ether}();               // honest deposits
        Assert.equal(wallet.totalAssets(), 3 ether, "setup: wallet holds 3 ETH");

        attacker.attackDrain{value: 1 ether}();         // stake 1, bounce until empty

        Assert.equal(wallet.totalAssets(), 0, "wallet drained to zero");
        Assert.ok(
            address(attacker).balance >= 4 ether,
            "attacker recovered its stake plus all honest funds"
        );
    }
}

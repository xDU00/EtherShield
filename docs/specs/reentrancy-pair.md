# Pair 1 — Reentrancy: contract specs

Author: Hilmi Ouelhazi (Member 1)
Scope: single-function and cross-function reentrancy (SWC-107).
Network: local only (Remix VM). No real keys or funds.

Two vulnerable contracts, each with a matching fixed version. The attacker
contracts talk to both through a shared interface, so the same exploit runs
against the vulnerable and the fixed contract unchanged.

---

## Contract 1 — EtherBank (single-function reentrancy)

A minimal ETH bank.

| Function | Description |
|---|---|
| `deposit()` payable | Credits `msg.value` to `balances[msg.sender]`. |
| `withdraw()` | Sends the caller its whole balance, then sets it to zero. |
| `balances(address)` view | Public mapping getter. |
| `totalAssets()` view | ETH held by the contract. |

**Intended behaviour:** a user withdraws exactly what they deposited.

**Flaw:** `withdraw()` performs the external ETH transfer *before* zeroing the
balance (interaction before effect). A contract caller re-enters `withdraw()`
from its `receive()` while the balance still reads the old value, and is paid
again. This is the single-function case: the re-entered function is the same
one that made the external call.

**Fixed version — `EtherBankFixed`:** checks-effects-interactions. The balance
is set to zero before the external call, so a re-entrant call reads zero and
reverts. Same interface, identical behaviour for honest users.

---

## Contract 2 — SharedWallet (cross-function reentrancy)

An ETH wallet that also supports internal transfers between users.

| Function | Description |
|---|---|
| `deposit()` payable | Credits `msg.value` to `balances[msg.sender]`. |
| `transfer(address to, uint256 amount)` | Moves internal balance to another user. |
| `withdraw()` | Sends the caller its whole balance, then sets it to zero. |
| `balances(address)` view | Public mapping getter. |
| `totalAssets()` view | ETH held by the contract. |

**Intended behaviour:** balance can be moved internally or withdrawn as ETH,
but every unit of balance can leave the wallet only once.

**Flaw:** `withdraw()` again sends ETH before zeroing the balance. During that
call the attacker re-enters a *different* function, `transfer()`, which reads
the same stale balance and moves it to a second account. The balance is then
spent twice: once as ETH paid out, once as internal credit that is withdrawn
later. `transfer()` is correct on its own — the bug is the interaction between
the two functions over shared state.

**Fixed version — `SharedWalletFixed`:** two layers.
1. Checks-effects-interactions in `withdraw()`.
2. OpenZeppelin `ReentrancyGuard` (`nonReentrant`) on **both** `withdraw()` and
   `transfer()`. A shared lock is what actually stops the cross-function case;
   CEI on `withdraw()` alone would not protect `transfer()`.

---

## Files

```
contracts/vulnerable/EtherBank.sol
contracts/vulnerable/SharedWallet.sol
contracts/attackers/EtherBankAttacker.sol
contracts/attackers/SharedWalletAttacker.sol      (+ Accomplice)
contracts/fixed/EtherBankFixed.sol
contracts/fixed/SharedWalletFixed.sol
tests/EtherBank_attack_test.sol                    (2 exploit tests)
tests/SharedWallet_attack_test.sol                 (2 exploit tests)
tests/EtherBankFixed_test.sol                       (non-regression)
tests/SharedWalletFixed_test.sol                    (non-regression)
audit/reentrancy/                                   (Slither output + summary)
docs/notes/reentrancy-fundamentals.md
docs/report/reentrancy-report.md
```

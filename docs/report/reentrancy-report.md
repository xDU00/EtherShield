# EtherShield — Audit report: Pair 1, Reentrancy

Author: Hilmi Ouelhazi (Member 1)
Vulnerability class: Reentrancy (SWC-107, CWE-841)
Contracts: `EtherBank` (single-function), `SharedWallet` (cross-function)
Environment: local network only (Remix VM). No real keys or funds.

---

## Finding 1 — Single-function reentrancy in `EtherBank.withdraw()`

### Description
`withdraw()` sends the caller its full ETH balance with a low-level `.call`
before it sets that balance to zero. The external call transfers control to the
caller's `receive()`, which can call `withdraw()` again while the stored balance
is still the original amount. Each re-entry is paid in full.

### Severity
**Critical.** Unauthenticated, no special preconditions, directly drains ETH.
- Likelihood: High — any address can call `withdraw`; the exploit is a few lines.
- Impact: High — total loss of all deposited ETH.

### Impact
An attacker deposits a small stake and repeatedly re-enters until the contract
is empty, taking every other user's deposit. A single-re-entry variant takes
only double the stake but leaves the contract owing more than it holds, so the
last honest withdrawer is locked out (insolvency). Loss is bounded only by the
ETH in the contract.

### Proof of concept
`contracts/attackers/EtherBankAttacker.sol` + `tests/EtherBank_attack_test.sol`.
- `test1_drainStealsHonestFunds`: honest user deposits 3 ETH, attacker stakes
  1 ETH and walks away with all 4 ETH; contract balance ends at 0.
- `test2_stealthLeavesBankInsolvent`: attacker re-enters once, takes 2x its
  stake; the honest user's later `withdraw()` reverts.
Both tests pass against the vulnerable contract (Remix unit tests).

### Fix
`contracts/fixed/EtherBankFixed.sol`. Apply checks-effects-interactions: set
`balances[msg.sender] = 0` **before** the external call. A re-entrant call then
reads a zero balance and reverts on the `require(amount > 0)` check. No external
dependency needed for the single-function case.

### Validation
`tests/EtherBankFixed_test.sol`: the same two attacks now revert, the honest
3 ETH is untouched, and normal deposit/withdraw still returns the full balance.
Slither no longer reports `reentrancy-eth`.

### Remaining limitations
`reentrancy-events` still fires because `Withdrawn` is emitted after the
external call. With CEI applied this is cosmetic (event ordering only), but it
could be silenced by emitting before the call. `.call` is kept intentionally as
the recommended ETH-transfer method.

---

## Finding 2 — Cross-function reentrancy in `SharedWallet` (`withdraw` → `transfer`)

### Description
`withdraw()` sends ETH before zeroing the caller's balance (same ordering
flaw). During that call the attacker re-enters `transfer()` — a *different*
function — which reads the same stale balance and moves it to a second,
attacker-controlled account. The balance leaves the wallet twice: once as ETH
paid by `withdraw()`, once as internal credit the accomplice withdraws
afterwards. `transfer()` is correct in isolation; the vulnerability is the
shared-state interaction between the two functions.

### Severity
**Critical.** Same reasoning as Finding 1. Additionally dangerous because a
reentrancy guard placed only on `withdraw()` would *not* stop it — a common
incomplete fix.

### Impact
One stake in, two (or more) out, paid from other users' deposits. The ping-pong
variant bounces one balance between two attacker accounts and drains the wallet
completely.

### Proof of concept
`contracts/attackers/SharedWalletAttacker.sol` (with `Accomplice`) +
`tests/SharedWallet_attack_test.sol`.
- `test1_crossFunctionDoubleSpend`: 1 ETH staked, 2 ETH extracted.
- `test2_pingPongDrain`: wallet holding 3 honest ETH is drained to 0; attacker
  recovers ≥ 4 ETH.
Both pass against the vulnerable contract.

### Fix
`contracts/fixed/SharedWalletFixed.sol`. Two layers:
1. Checks-effects-interactions in `withdraw()`.
2. OpenZeppelin `ReentrancyGuard` with `nonReentrant` on **both** `withdraw()`
   and `transfer()`. The shared lock is the actual fix for the cross-function
   case: while `withdraw()` holds the lock, a re-entrant `transfer()` reverts.

### Validation
`tests/SharedWalletFixed_test.sol`: both attacks revert, honest funds stay at
3 ETH, and the normal deposit → transfer → withdraw flow still works. Slither no
longer reports `reentrancy-eth`, and `reentrancy-events` is also gone (the lock
removes the re-entrant path entirely).

### Remaining limitations
- `transfer(address,uint256)` matches the ERC-20 signature and trips Slither's
  `erc20-interface` detector even though this is not a token; renaming (e.g.
  `move`) would remove the ambiguity.
- `dead-code` is reported inside OpenZeppelin's `ReentrancyGuard` (unused helper)
  — library code, no action.
- The guard adds one storage slot and a small gas cost per guarded call,
  accepted as defence-in-depth.

---

## Summary

| Finding | Contract | Class | Severity | Status after fix |
|---|---|---|---|---|
| 1 | `EtherBank` | Single-function reentrancy | Critical | Fixed (CEI), attacks revert |
| 2 | `SharedWallet` | Cross-function reentrancy | Critical | Fixed (CEI + ReentrancyGuard), attacks revert |

Dynamic tests (4 exploit, 6 non-regression) and Slither static analysis agree:
both bugs are exploitable on the vulnerable contracts and closed on the fixed
ones. Full detector-by-detector classification is in
`audit/reentrancy/SUMMARY.md`.

# Reentrancy — fundamentals notes

Author: Hilmi Ouelhazi (Member 1)

## What it is

Reentrancy happens when a contract makes an external call (sending ETH, or
calling another contract) before it finishes updating its own state. The
called party can call back into the original contract while it is still in a
half-updated state and act on values that are about to change. SWC-107; the
2016 "The DAO" hack is the canonical example.

Any ETH transfer with `.call{value:...}("")` hands control to the recipient:
if the recipient is a contract, its `receive()` / `fallback()` runs and can
call back in. That is the entry point for the attack.

## The ordering rule: Checks-Effects-Interactions (CEI)

Write every state-changing function in this order:

1. **Checks** — validate inputs and preconditions (`require`).
2. **Effects** — update this contract's own state (set balances, flags).
3. **Interactions** — only now call other contracts or send ETH.

The bug in both lab contracts is interactions-before-effects: ETH is sent
while the balance still holds its old value.

## Two shapes of the bug

- **Single-function reentrancy** — the attacker re-enters the *same* function
  that made the external call (`withdraw` → `withdraw`). CEI alone fixes it.
- **Cross-function reentrancy** — the attacker re-enters a *different* function
  that shares state with the first (`withdraw` → `transfer`). A guard on the
  first function alone is not enough; you need a lock shared across every
  function that touches that state, or CEI applied so no function ever runs on
  stale state.

## Defences (in order of preference)

1. **Checks-Effects-Interactions** — free, no dependency, fixes the common case.
2. **Reentrancy guard (mutex)** — a lock that reverts any re-entrant call.
   OpenZeppelin `ReentrancyGuard` / `nonReentrant`. Needed for the
   cross-function case; put it on every function in the shared-state group.
3. **Pull-over-push payments** — record what is owed and let users withdraw in a
   separate transaction, shrinking the window where an external call runs.

Guards cost a little gas (an extra storage slot read/write). CEI costs nothing
and should be the default; the guard is defence-in-depth and the real fix when
multiple functions share state.

## How we prove it in this lab

- Each vulnerable contract ships with an attacker contract and 2 Remix unit
  tests that drain or double-spend it — the tests pass, proving the bug.
- Each fix is the same contract with CEI (and a guard where needed). The same
  attacks are rerun against the fixed contract and now revert, while honest
  deposit/transfer/withdraw still work.
- Slither confirms: `reentrancy-eth` (high) fires on the vulnerable contracts
  and is absent on the fixed ones.

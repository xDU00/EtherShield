# Slither audit — Pair 1 (Reentrancy)

Author: Hilmi Ouelhazi (Member 1)
Tool: Slither 0.11.6, solc 0.8.26.

## How to reproduce

```bash
# from repo root, with @openzeppelin available (node_modules or Remix .deps)
slither contracts/vulnerable/EtherBank.sol      --solc-remaps "@openzeppelin/=node_modules/@openzeppelin/"
slither contracts/vulnerable/SharedWallet.sol   --solc-remaps "@openzeppelin/=node_modules/@openzeppelin/"
slither contracts/fixed/EtherBankFixed.sol      --solc-remaps "@openzeppelin/=node_modules/@openzeppelin/"
slither contracts/fixed/SharedWalletFixed.sol   --solc-remaps "@openzeppelin/=node_modules/@openzeppelin/"
```

Raw output per contract is saved next to this file as `*.txt` (human-readable)
and `*.json` (machine-readable).

## Detector results

| Detector | Severity | EtherBank | SharedWallet | EtherBankFixed | SharedWalletFixed |
|---|---|:--:|:--:|:--:|:--:|
| `reentrancy-eth` | High | ✅ fires | ✅ fires | — gone | — gone |
| `reentrancy-events` | Low | ✅ | ✅ | ✅ | — gone |
| `low-level-calls` | Informational | ✅ | ✅ | ✅ | ✅ |
| `solc-version` | Informational | ✅ | ✅ | ✅ | ✅ |
| `erc20-interface` | Informational | — | ✅ | — | ✅ |
| `dead-code` | Informational | — | — | — | ✅ |

## Classification (real vs false positive)

**`reentrancy-eth` — High — REAL.** The core finding. On both vulnerable
contracts Slither reports state written after an external `.call` that sends
ETH. This is exactly the bug the exploit tests drain. It disappears on both
fixed contracts, which is the headline evidence that the fix works.

**`reentrancy-events` — Low — REAL on vulnerable, FALSE POSITIVE on
EtherBankFixed.** On the vulnerable contracts it is the same root cause (an
event emitted in a function with an unprotected external call). On
`EtherBankFixed` it still fires because `Withdrawn` is emitted after the
external call — but the balance is already zeroed (CEI), so the only effect is
event ordering, not fund loss. Accepted. It is gone on `SharedWalletFixed`
because the `nonReentrant` lock removes the re-entrant path entirely.

**`low-level-calls` — Informational — FALSE POSITIVE (by design).** Slither
flags `msg.sender.call{value: amount}("")`. Using `.call` for ETH transfer is
the current recommended pattern (over `transfer`/`send`, which cap gas at
2300). We keep it deliberately; the safety comes from CEI + the guard, not from
avoiding `.call`.

**`solc-version` — Informational — ACCEPTED.** The pragma is `^0.8.20`; the lab
pins and compiles with 0.8.26. Not a vulnerability.

**`erc20-interface` — Informational — FALSE POSITIVE.** `SharedWallet` has a
`transfer(address,uint256)` whose signature matches ERC-20, but it is a wallet
balance move, not a token. No funds impact. Could be renamed (e.g.
`move`) to avoid confusion, noted as a limitation.

**`dead-code` — Informational — FALSE POSITIVE.** From OpenZeppelin
`ReentrancyGuard` (`_reentrancyGuardEntered()` is unused by our contract).
Library code, no action.

## Bottom line

The static analyzer independently finds the high-severity reentrancy on the
vulnerable contracts and reports it cleared on the fixed contracts, matching
the dynamic exploit/non-regression tests. All remaining findings are
informational or accepted, with reasons above.

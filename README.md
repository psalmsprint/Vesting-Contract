# Vesting Contract

This project implements a token vesting system built with Foundry. It lets an owner lock tokens for beneficiaries and release them gradually over time according to predefined schedules.

---

## Overview

The contract manages how tokens are distributed over a vesting period, ensuring fair and transparent token release. It supports:

* Custom start times, cliffs, and durations
* Gradual release over time
* Revocation by the owner, returning unvested tokens to the treasury
* Multiple beneficiaries, each with an independent schedule
* Full event tracking for every state change

This contract is designed to be production-minded and tested under edge conditions, including time-based fuzzing and access-control checks.

---

## Core features

* **Owner controlled** — Only the deployer (owner) can create or revoke vesting schedules.
* **ERC20 token support** — Works with standard ERC20 tokens.
* **Revocable vesting** — The owner can revoke schedules and reclaim unvested tokens.
* **Time-based logic** — Vesting and cliff durations are driven by block timestamps.
* **Event transparency** — Emits `VestingCreated`, `Release`, and `TreasuryTransfer` for on-chain tracking.

---

## Key functions

|                  Function | Description                                                          |
| ------------------------: | -------------------------------------------------------------------- |
| `createVestingSchedule()` | Owner sets up a new vesting schedule for a beneficiary.              |
|               `release()` | Beneficiary claims their vested tokens.                              |
|                `revoke()` | Owner ends a vesting schedule and reclaims unvested tokens.          |
|      `releasableAmount()` | Returns how many tokens a beneficiary can claim at the current time. |
|          `vestedAmount()` | Calculates total tokens vested up to the current time.               |

---

## Testing

All tests are written in **Foundry**.

Run the full suite:

```bash
forge test -vvvv
```

Tests cover:

* Constructor validation
* Schedule creation and revocation
* Releasable amount logic
* Event emissions
* Reentrancy and invalid-input protection

Mocks included in tests:

* `ERC20Mock` (OpenZeppelin) for token simulation
* `BadDeployer` for invalid deployment tests
* Optional attacker mocks to verify reentrancy resilience

---

## Deployment

Deployment helpers in the repo:

* `DeployVesting.s.sol` — handles deployment logic
* `HelperConfig.s.sol` — provides token and treasury address configuration

Run a local deployment script:

```bash
forge script script/DeployVesting.s.sol --fork-url http://localhost:8545 --broadcast
```

---

## Security considerations

* Access control enforced via OpenZeppelin’s `Ownable`.
* Reentrancy protection is in place and tested.
* Token transfers are checked for success; tests include tokens that revert or return `false`.
* Revoke logic prevents double release of funds.
* For production: prefer treasury as a multisig or timelock and consider a `SafeERC20` pattern for tokens that omit return values.

---

## License

MIT License

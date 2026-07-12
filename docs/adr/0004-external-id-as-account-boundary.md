# ADR-0004: External ID as the per-account trust boundary

## Status
Accepted

## Context
Because every deployment passes through the same gateway (hop-1), the hop-1
identity alone cannot distinguish workloads. A hop-2 role that trusts "the
gateway account" as principal authenticates the *account* a call comes from —
but not *which workload* is calling. So principal-pin alone would let any
deployment assume any workload's role.

## Decision
Each workload account's hop-2 role additionally requires a **distinct external
ID**, held only in that workload's GitHub environment as a secret. The trust
policy verifies it with `StringEquals`.

## Consequences
- **+** Isolation becomes a property of the trust policy: Workload A's run
  presents A's external ID and can only assume A's role; presenting it to B's
  role is denied.
- **+** Defends the "one shared caller reaching many targets" shape — the same
  problem class as the classic confused-deputy scenario.
- **−** One external ID to manage per account (hence per-account GitHub
  environments).
- **−** An external ID is **not** a cryptographic secret; its security value
  comes from being *required and distinct*, combined with the principal pin.

> **Why this ADR exists:** a hop-2 role missing the external-ID condition still
> deploys correctly and gives no error — it fails *open*, silently. This is the
> single place the design can lose its isolation by accident, so the control is
> recorded explicitly.

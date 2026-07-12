# ADR-0003: Role chaining through a gateway account

## Status
Accepted

## Context
With OIDC and many target accounts, there are two shapes: (a) every workload
account trusts GitHub directly, or (b) GitHub authenticates once into a single
gateway account that the workload accounts trust, and the pipeline chains from
there into each target.

## Decision
Chain: GitHub → gateway account (hop-1) → workload account (hop-2). The OIDC
trust relationship with GitHub is registered once, in the gateway account.

## Consequences
- **+** The federation relationship is centralized in one auditable account;
  workload accounts trust the gateway, not GitHub directly.
- **+** Tightening, rotating, or revoking GitHub federation is a one-place
  change instead of an edit across every account.
- **+** A single controlled entry point for all deployments.
- **−** Adds a hop.
- **−** STS caps a *chained* session at 1 hour regardless of the role's max
  duration, so a single `apply` must complete within it. Fine for the stacks
  here; direct OIDC (ADR-0002 applied per account) is the escape hatch for a
  genuinely long-running apply.

**Trade-off accepted:** for an estate that grows by adding accounts,
centralizing federation behind one gateway is worth the extra hop and the
session cap.

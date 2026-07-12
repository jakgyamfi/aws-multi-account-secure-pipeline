# ADR-0002: OIDC federation; no static AWS credentials

## Status
Accepted

## Context
CI/CD must authenticate to AWS to deploy. Static access keys stored as CI
secrets are a standing liability: they can leak, they must be rotated, and their
blast radius is long-lived.

## Decision
GitHub Actions authenticates to AWS via OpenID Connect. The workflow presents a
short-lived OIDC token that is exchanged for temporary AWS credentials. No
static access keys exist anywhere in the system.

## Consequences
- **+** No long-lived credentials to leak or rotate.
- **+** Access is scoped to a specific repository and environment via the
  token's `sub` claim.
- **+** Sessions are time-bounded and auditable.
- **−** Requires registering an OIDC provider and configuring trust policies.
- **−** Trust policies must be written carefully — scoped `sub`, `aud`
  conditioned, no cross-boundary wildcards — or they silently widen access.

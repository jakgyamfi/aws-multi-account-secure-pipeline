# Architecture Decision Records

Lightweight records of the non-obvious decisions in this platform. Each states
the context, the decision, and — importantly — its *consequences*, including
the cost. A decision documented only by its benefit isn't a decision; it's a
sales pitch.

| # | Decision | Status |
|---|---|---|
| [0001](0001-account-per-workload-isolation.md) | Account-per-workload as the isolation boundary | Accepted |
| [0002](0002-oidc-federation-no-static-credentials.md) | OIDC federation; no static AWS credentials | Accepted |
| [0003](0003-role-chaining-via-gateway-account.md) | Role chaining through a gateway account | Accepted |
| [0004](0004-external-id-as-account-boundary.md) | External ID as the per-account trust boundary | Accepted |
| [0005](0005-immutable-sha-pinning.md) | Immutable SHA pinning for pipeline dependencies | Accepted |
| [0006](0006-automated-dependency-vigilance.md) | Automated dependency vigilance | Accepted |
| [0007](0007-per-account-terraform-state.md) | Per-account Terraform state | Accepted |

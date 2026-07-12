# ADR-0001: Account-per-workload as the isolation boundary

## Status
Accepted

## Context
Several distinct workloads must run in AWS with real isolation between them —
for security, blast radius, and cost attribution. The candidates are a single
account with VPC/tag separation, or a separate account per workload under an
Organization.

## Decision
One AWS account per workload, under an Organization, with production separated
from non-production. The account — not a VPC or a tag — is the primary
isolation boundary.

## Consequences
- **+** IAM, service quotas, blast radius, and billing all align to the account,
  which is the strongest isolation AWS offers.
- **+** Clean per-workload cost attribution via consolidated billing.
- **+** A compromise or a runaway process in one account is bounded by it.
- **−** More accounts to operate; cross-account access must be deliberate
  (addressed by the federated pipeline, ADR-0002/0003).
- **−** Baseline concerns (guardrails, tagging, logging) must be applied per
  account rather than once.

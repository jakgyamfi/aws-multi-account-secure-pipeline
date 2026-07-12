# ADR-0007: Per-account Terraform state

## Status
Accepted

## Context
Terraform state binds a root configuration to the resources it manages. Options:
one shared state for the whole estate, or one state per account.

## Decision
One root configuration and one S3 state per account, keyed per account, with
S3-native locking (no DynamoDB table).

## Consequences
- **+** A mistake or destroy in one account's state cannot reach another's —
  state isolation mirrors account isolation.
- **+** Smaller state files, faster plans, and an independent apply cadence per
  account.
- **+** Maps cleanly onto a CI matrix of one job per account.
- **−** More state keys to manage.
- **−** Cross-account references go through remote-state reads or SSM rather
  than direct in-state references.
- **−** Splitting an account's state later (e.g. network vs. compute) is a
  deliberate `terraform state mv` migration, not just a code move — moving the
  code without moving the state risks recreating live resources.

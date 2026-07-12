# ADR-0005: Immutable SHA pinning for pipeline dependencies

## Status
Accepted

## Context
The pipeline consumes third-party GitHub Actions and cross-repo reusable
workflows, each referenced by a version. Tags and branches are **mutable** — a
maintainer, or an attacker who compromises the upstream account, can repoint a
tag like `v4` to entirely different code. That code then runs inside a pipeline
holding production credentials. Documented compromises of popular, widely-used
actions have made this a real, exploited vector rather than a theoretical one.

## Decision
Pin every third-party action and every cross-repo workflow to a **full commit
SHA** — an immutable reference that cannot be moved out from under the pipeline.
The human-readable version is kept as a trailing comment.

## Consequences
- **+** The pipeline runs only reviewed, immutable code; an upstream compromise
  cannot change what executes.
- **+** Reproducible runs — the same reference always resolves to the same code.
- **−** Pins never update on their own: security patches and bug fixes require a
  deliberate bump, and stale pins rot **invisibly** because nothing forces the
  issue. Offset by ADR-0006.
- **−** Operational subtlety: when a pinned target changes, the consumer's pin
  must be advanced — and a *re-run* replays the pinned SHA rather than newer
  code, so troubleshooting a pinned pipeline means checking *which version*, not
  only *what the code says*.

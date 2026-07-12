# ADR-0006: Automated dependency vigilance

## Status
Accepted

## Context
SHA pinning (ADR-0005) freezes the supply chain but shifts a maintenance burden
onto human memory. The failure mode is unpatched, stale pins that nothing forces
anyone to update. The two naive responses are both wrong: floating the versions
again (insecure), or absorbing the manual maintenance forever (unsustainable —
pins quietly rot).

## Decision
Move the maintenance cost off human attention and onto automation. Dependabot
watches the pinned dependencies and opens pull requests that advance each commit
SHA as new versions ship, keeping the immutable pin and its version comment in
lockstep. Cross-repo version propagation and tracking are automated, and every
update lands as a reviewable change a human approves.

## Consequences
- **+** Holds both properties at once: immutable at runtime, fresh over time.
- **+** The engineer stays in the *decision* loop (approve the update) and out
  of the *toil* loop (remembering to check).
- **+** Security patches surface promptly despite pinning.
- **−** The automation itself must be maintained.
- **−** Requires review discipline: pins are only as fresh as the PRs get
  merged, so unreviewed update PRs must not pile up.

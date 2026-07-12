# Architecture

A deeper walkthrough of the three things that make this platform work: the
federated two-hop authentication flow, the per-account state model, and the
Terraform module composition. For the decisions *behind* these, see the
[ADRs](adr/).

## 1. Two-hop federated authentication

There are no static AWS credentials anywhere in this system. Every path into
every account is a short-lived, federated session, established in two hops.

### Hop 1 — GitHub OIDC into the gateway account

GitHub Actions issues a signed OIDC token for each workflow run. The token's
`sub` claim identifies the run precisely — repository and environment, e.g.
`repo:your-org/infrastructure:environment:workload-a-prod`.

A single **gateway account** registers GitHub as an OIDC identity provider and
hosts one `hop-1` role. Its trust policy accepts the run only if the token's
`sub` matches one of the known deployment environments and its `aud` is
`sts.amazonaws.com`. Matching is exact (`StringEquals`) with no wildcard across
account boundaries — a wildcard in the repository position would let *any*
repo in the org assume the role, which is the most common way this pattern is
weakened.

The gateway is a **yes/no gate on entry**. It certifies "this run is allowed to
become an AWS identity." It does not, and cannot, decide *which workload* the
run is for — every deployment, regardless of target, receives the same hop-1
session.

### Hop 2 — cross-account AssumeRole into the workload account

From the hop-1 session, the pipeline assumes a `hop-2` role in the specific
workload account it is deploying. That role's trust policy requires two things:

1. **Principal** = the gateway account (only something that already cleared
   hop-1 can knock).
2. **External ID** = a value unique to that workload account, checked with
   `StringEquals`.

The external ID is the load-bearing control. Because every run passes through
the same gateway, the principal check alone cannot tell workloads apart — it
authenticates the *account* the call comes from, not the *intent*. The external
ID does. In this design, the only thing that knows Workload A's external ID is
Workload A's GitHub environment, where it lives as a secret. So a run scoped to
Workload B presents B's external ID, and A's trust policy denies it.

> **Failure mode worth naming:** a hop-2 role that pins the principal but omits
> the external-ID check still deploys correctly — every run succeeds — while
> being assumable from *any* environment. It fails *open*, silently. The
> external ID is what closes it. See [ADR-0004](adr/0004-external-id-as-account-boundary.md).

### Why chain instead of federating each account directly

GitHub could be registered as an OIDC provider in every workload account
directly, skipping the gateway. Chaining centralizes the federation
relationship in one auditable account — workload accounts trust the gateway,
not GitHub — so tightening or rotating federation is a one-place change, and
there is a single controlled entry point for the whole estate. The trade is an
extra hop and a 1-hour cap on the chained session. See
[ADR-0003](adr/0003-role-chaining-via-gateway-account.md).

## 2. Per-account Terraform state

Terraform state binds a root configuration to the real resources it manages.
Here, each account is its own root configuration with its own S3 state, keyed
per account, using S3-native locking (no DynamoDB table required).

State isolation mirrors account isolation: a mistake or a destroy in one
account's state cannot reach another's. It also keeps state files small and
plans fast, and lets each account deploy on its own cadence — which maps
cleanly onto a CI matrix of one job per account.

Cross-account references, when needed, go through remote-state reads or SSM
parameters rather than direct in-state references — so a compute stack that
needs a network stack's VPC ID reads it across the boundary rather than sharing
one state. See [ADR-0007](adr/0007-per-account-terraform-state.md).

## 3. Terraform module composition

Three small modules, composed per account:

- **`baseline`** — the single source of truth for org-wide constants (project,
  owner) and the standard tag set. Defined once; every account inherits it and
  passes only its own `environment`. Changing tagging across the estate is a
  one-file edit.
- **`vpc`** — a three-tier VPC (public / private-app / private-data across two
  AZs). Subnets are *derived* from a single `/16` via `cidrsubnet`, so an
  account passes only its CIDR — there are no hand-written subnet maps to
  fat-finger. The data tier is route-isolated (no default route).
- **`tenant-storage`** — per-tenant encrypted S3 (SSE-KMS with a
  customer-managed key, bucket keys enabled) for *siloed* workloads only.

Account roots are thin wrappers: they call the modules and hold nothing but
their own per-account values (CIDR, environment name, bucket name) in
`variables.tf`. Two shapes exist — with `tenant-storage` (siloed workloads) and
without (pooled workloads) — because tenancy model, not uniformity, decides
which modules an account composes.

## 4. Multi-repo topology (source environment)

This reference inlines everything into one repository for readability. In the
source environment the layout is multi-repo:

- A central **`.github` repository** holds the reusable workflows
  (`deploy.yml`, `deploy-terraform.yml`) — the deployment logic and the
  credentials it uses.
- Each infrastructure repository has a thin **consumer workflow** that calls the
  central `deploy.yml`, pinned to a specific commit SHA.

The benefit: the deployment logic and its production access sit behind a single
reviewed, SHA-pinned boundary shared across every consuming repo. A change to
how production is deployed is one reviewed change in one place, and nothing on
the central side alters what runs against production unless a consumer
deliberately advances its pin. Secrets do not cross the reusable-workflow
boundary automatically — each caller forwards them explicitly.

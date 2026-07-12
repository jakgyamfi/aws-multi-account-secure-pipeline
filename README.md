# Secure Multi-Account AWS Deployment Pipeline

> Reference architecture for deploying Terraform across an isolated, multi-account AWS organization — **zero long-lived credentials**, **per-account blast-radius isolation**, and a **supply-chain-hardened CI/CD pipeline** that stays operable on day two.

This repository is a **sanitized reference implementation** distilled from production infrastructure work. It exists to demonstrate not only *what* was built, but the *reasoning and trade-offs* behind each decision — captured as lightweight [Architecture Decision Records](docs/adr/).

> **Sanitized.** Account IDs, organization names, workload names, and bucket names are placeholders or AWS-documentation example values. Nothing here is a live configuration. See [Sanitization](#sanitization).

---

## The problem this solves

Deploying infrastructure-as-code to a single AWS account is straightforward. Doing it across *many* accounts — safely, repeatably, and without a single mistake or compromise cascading across the estate — is not.

This platform targets an organization where:

- **each workload lives in its own AWS account**, production separated from non-production, so a blast radius is bounded by an account boundary;
- **no static AWS access keys exist anywhere** in the CI/CD system — all cloud access is short-lived and federated;
- **one reusable pipeline** deploys to every account, fanned out by a build matrix, with strict per-account isolation;
- **the pipeline itself is treated as an attack surface**, not a trusted black box.

---

## Architecture

```mermaid
flowchart TB
    subgraph gh["GitHub Actions (consumer repo)"]
        push["Push to main"] --> reuse["Reusable deploy workflow"]
        reuse --> matrix["Matrix — one job per account"]
    end

    matrix -->|"OIDC token (short-lived)"| gw

    subgraph aws["AWS Organization"]
        gw["Gateway account<br/>hop-1 role<br/>trusts GitHub OIDC"]
        gw -->|"AssumeRole + external ID A"| wa["Workload A account<br/>hop-2 role"]
        gw -->|"AssumeRole + external ID B"| wb["Workload B account<br/>hop-2 role"]
        wa --> was[("S3 state<br/>+ native lock")]
        wa --> wai["VPC / resources"]
        wb --> wbs[("S3 state<br/>+ native lock")]
        wb --> wbi["VPC / resources"]
    end
```

**Two-hop federated access.** GitHub Actions authenticates to a single **gateway account** using OpenID Connect — the workflow presents a short-lived OIDC token, and the gateway's `hop-1` role trusts that token's identity, scoped to a specific repository and environment. No access keys are stored anywhere.

From the gateway, the pipeline assumes a `hop-2` role in the specific **workload account** being deployed to. This is where isolation is enforced: each workload account's role trusts *only the gateway account as principal* **and** requires a **distinct external ID** unique to that account. The gateway is a shared entry point every deployment passes through, but it cannot discriminate between workloads — the external-ID check at hop-2 is what guarantees a deployment scoped to Workload A can never assume Workload B's role. (See [ADR-0004](docs/adr/0004-external-id-as-account-boundary.md).)

**Per-account state.** Every account has its own Terraform state in S3, keyed per account, with S3-native locking. A mistake or destroy in one account's state cannot touch another's. (See [ADR-0007](docs/adr/0007-per-account-terraform-state.md).)

---

## Design principles

- **The account is the primary isolation boundary** — not a VPC, not a tag. IAM, quotas, blast radius, and billing all align to it.
- **No long-lived credentials** — OIDC federation for CI; the same principle extends to IAM Roles Anywhere for unattended workloads.
- **Least privilege, enforced structurally** — per-account external IDs make isolation a property of the trust policy, not a convention.
- **Supply-chain integrity** — every third-party action and cross-repo workflow is pinned to an immutable commit SHA.
- **Operable on day two** — controls are chosen for their maintenance cost, not just their security value. Vigilance is automated, not left to human memory.
- **Explicit trade-offs** — every non-obvious decision is recorded with its cost, not just its benefit.

---

## Security posture

What this architecture defends against, by design:

| Threat | Control |
|---|---|
| Leaked / stolen static credentials | None exist — short-lived OIDC tokens only |
| One workload reaching into another | Per-account external ID at hop-2; distinct trust per account |
| Over-broad CI trust | Trust policies pin exact repo + environment `sub` claims (`StringEquals`, `aud` conditioned) — no wildcards across account boundaries |
| Compromised / repointed upstream dependency | Immutable SHA pins — the pipeline runs only reviewed code |
| Unreviewed production change | Plan generated and surfaced for manual approval *before* apply |
| Insecure IaC merged | Static analysis (Trivy) gates the pipeline, blocking on HIGH/CRITICAL |
| State corruption / concurrent writes | Per-account isolated state with locking |

---

## Supply-chain integrity — the flagship

A CI/CD pipeline is not self-contained: it pulls in third-party actions and shared workflows, each referenced by a version. Those references are usually **mutable tags** a maintainer — or an attacker who compromises one — can silently repoint to different code, code that then runs inside the pipeline holding production credentials.

Every dependency here is pinned to a **full commit SHA** — an immutable reference that cannot be moved. If an upstream action is compromised tomorrow, this pipeline keeps running the exact code that was reviewed.

That control has a second face: **immutable pins never update** — not for security patches, not for fixes — and stale pins rot invisibly because nothing forces the issue. Rather than abandon pinning (insecure) or absorb the maintenance forever (unsustainable), the maintenance cost is **moved onto automation**:

- **Dependabot** ([`.github/dependabot.yml`](.github/dependabot.yml)) watches the pinned dependencies and opens pull requests that advance each SHA as new versions ship, keeping the immutable pin and its human-readable version comment in lockstep.
- Version bumps surface as **reviewable changes a human approves** — keeping the engineer in the *decision* loop and out of the *toil* loop.

The result holds both properties at once: locked at runtime, fresh over time. (See [ADR-0005](docs/adr/0005-immutable-sha-pinning.md) and [ADR-0006](docs/adr/0006-automated-dependency-vigilance.md).)

---

## Design decisions

The reasoning behind each major choice is recorded as an ADR:

| # | Decision |
|---|---|
| [0001](docs/adr/0001-account-per-workload-isolation.md) | Account-per-workload as the isolation boundary |
| [0002](docs/adr/0002-oidc-federation-no-static-credentials.md) | OIDC federation; no static AWS credentials |
| [0003](docs/adr/0003-role-chaining-via-gateway-account.md) | Role chaining through a gateway account (vs. direct OIDC per account) |
| [0004](docs/adr/0004-external-id-as-account-boundary.md) | External ID as the per-account trust boundary |
| [0005](docs/adr/0005-immutable-sha-pinning.md) | Immutable SHA pinning for all pipeline dependencies |
| [0006](docs/adr/0006-automated-dependency-vigilance.md) | Automated dependency vigilance to offset the pinning cost |
| [0007](docs/adr/0007-per-account-terraform-state.md) | Per-account Terraform state |

---

## What's intentionally out of scope

This is the **platform and pipeline foundation**, not a complete application stack. Deliberately excluded, with rationale:

- **The compute / data layer** (ECS, RDS, etc.) — the VPC is provisioned as the landing zone; workload resources belong in follow-on modules per account.
- **NAT / VPC endpoints** — private subnets are provisioned without egress by default; egress (a NAT gateway, or VPC endpoints for ECR/S3/logs) is added when a workload needs it, to avoid standing cost before it's warranted.
- **Centralized log aggregation** — VPC flow logs and centralized audit logging to a dedicated log-archive account are a documented next step, not shown here.
- **Application secrets** — handled at the workload layer (e.g. Secrets Manager / SSM), out of scope for the deployment platform itself.

Listing what is *not* here — and why — is deliberate. Knowing where a boundary belongs is part of the design.

---

## Repository layout

```
.
├── README.md
├── docs/
│   ├── architecture.md              # deeper walkthrough of the auth flow, state, modules
│   └── adr/                          # architecture decision records
├── terraform/
│   ├── modules/
│   │   ├── baseline/                 # shared tags / org constants (one source of truth)
│   │   ├── vpc/                      # 3-tier VPC; subnets derived from a single /16
│   │   └── tenant-storage/           # per-tenant S3 (SSE-KMS, CMK) for siloed workloads
│   └── accounts/                     # thin per-account roots; each = its own state
│       ├── workload-a-prod/          # siloed workload  -> includes tenant-storage
│       ├── workload-a-staging/
│       ├── workload-b-prod/          # pooled workload   -> no tenant-storage
│       └── workload-b-staging/
├── iam/
│   ├── hop1-gateway-role-trust-policy.json
│   └── hop2-workload-role-trust-policy.json
└── .github/
    ├── dependabot.yml
    └── workflows/
        ├── deploy.yml                # orchestrator: lint/scan -> staging -> prod (gated)
        └── deploy-terraform.yml      # reusable per-account deploy (called by the matrix)
```

> In the source environment, the orchestrator and the reusable workflow live in a central `.github` repository and are called by a thin consumer workflow in the infrastructure repo — so the deployment logic and credentials sit behind one reviewed, SHA-pinned boundary shared across repos. This reference inlines them into one repo for readability; the multi-repo topology is described in [docs/architecture.md](docs/architecture.md).

---

## Design notes on the Terraform

- **Thin account roots.** Each account directory is a minimal wrapper that calls shared modules; per-account facts (CIDR, environment name, bucket name) live only in that account's `variables.tf`. Module code is written once and reused — so "change the tagging everywhere" or "change the VPC shape everywhere" is a one-file edit.
- **Subnets derived from one CIDR.** The VPC module carves public / app / data subnets across AZs from a single `/16`, so an account passes only its CIDR — no hand-maintained subnet maps to get wrong.
- **Tenancy shapes differ by workload.** Siloed workloads (instance-per-tenant) include the `tenant-storage` module with per-tenant encrypted buckets; pooled workloads omit it. The module set is composed per account, not applied uniformly.

---

## Sanitization

This repository was scrubbed for public release. Replaced with placeholders or AWS example values:

- **AWS account IDs** → documentation example IDs (`111122223333`, etc.)
- **Organization / repo names** → `your-org`, `infrastructure`
- **Workload names** → `workload-a`, `workload-b`
- **Bucket names** → generic `example-*` patterns
- **Approver identities** → `approver-one` / `approver-two` placeholders
- **CIDR ranges** → RFC 1918 example ranges

There are **no secrets, external-ID values, or credentials** in this repository by design — the trust policies reference secrets by name, and all sensitive values live in GitHub Environment secrets in the real deployment.

Before adapting this for real use: replace every placeholder, and note that `*.tfvars` and `*.tfstate` are git-ignored — never commit state or variable files that may contain sensitive values.

---

## Author

**Agyapong Gyamfi** — Cloud Security / DevSecOps Engineer.
Website: [agyaponggyamfi.com](https://agyaponggyamfi.com)

---

## License

MIT — see [LICENSE](LICENSE).

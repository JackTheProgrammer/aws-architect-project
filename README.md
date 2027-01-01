# Rahbar Logistics — AWS Architecture & Terraform Project

A modular, multi-track AWS architecture lab built with **Terraform HCL** for **Rahbar Logistics** (`ap-southeast-2`, Sydney). It implements least-privilege **IAM & workload identity** (Track 1) and a **3-AZ dual-stack VPC with defense-in-depth perimeter controls** (Track 2), backed by reproducible verification scripts, saved AWS CLI evidence, Mermaid diagrams, and a multi-page Draw.io architecture diagram.

> **Interactive Console:** This workspace also includes a read-only React + Express **Rahbar AWS Architect Console** that parses the Terraform modules, HCL concepts, IAM matrices, VPC topology, diagrams, and evidence directly from disk.

---

## Architecture Snapshot

| Property | Value |
|---|---|
| **AWS Account** | `036033293082` |
| **Region** | `ap-southeast-2` (`ap-southeast-2a`, `2b`, `2c`) |
| **VPC** | `vpc-0155b01cb79f28b39` (`rahbar-vpc-main`) |
| **IPv4 CIDR** | `10.20.0.0/16` (9 × `/24` subnets: 3 public, 3 private-app, 3 isolated-db) |
| **IPv6 CIDR** | `2406:da1c:1431:eb00::/56` (with Egress-Only IGW `eigw-06d05b43689813c1d`) |
| **Workload Data Bucket** | `rahbar-workload-data-036033293082-ap-southeast-2` (private, AES256, versioned) |
| **Bastion / SSH Posture** | Zero inbound port 22 rules — SSM Session Manager (`AmazonSSMManagedInstanceCore`) |
| **Full Diagram** | [`diagrams/full-architecture.drawio`](./diagrams/full-architecture.drawio) (3 tabs: **Overview**, **IAM**, **VPC**) |

---

## Verified Results Summary

| Track / Task | Scope | Verified Result | Status |
|---|---|---|---|
| **I1** | Account baseline & admin MFA | `devops-admin` MFA active; `AccountAccessKeysPresent: 0` | Documented (root MFA `0` noted) |
| **I2** | Workforce RBAC (9 users, 5 roles) | **120/120 PASS** on revised policy simulation matrix | Implemented with deviations |
| **I3** | Workload identity & S3 prefix isolation | **30/30 PASS** across `photos/`, `pod/`, `reports/` | Simulated PASS (live EC2 pending) |
| **I5** | ABAC squad isolation (`Squad` tag) | **8/8 PASS** incl. `explicitDeny` on tag-tampering | Verified |
| **I7** | Offboarding & least-privilege shrink | Contractor trust revoked; broad `s3:*`/`ec2:*` narrowed; workload roles active | Verified |
| **I8** | Live IAM incident troubleshooting | **6/6 fixed** (`PassRole`, `ListBucket` ARN, region lockout, KMS, trust principal, `ExternalId`) | Verified |
| **N1** | VPC & 9-subnet 3-AZ layout | `vpc-0155b01cb79f28b39`, `igw-00a180384e4cb4e5f`, 9 subnets (251 avail IPs each) | Verified |
| **N2** | Tiered route tables | Separate `public`, `private-app`, `isolated-db` tables (3 subnets each) | Verified |
| **N3** | Private IPv4 NAT egress | `nat-054480a3bb2a128c5` (`13.210.160.189`); DB tier remains isolated | Verified |
| **N4** | Chained SGs, DB NACL & Flow Logs | `sg-alb → sg-app:8080 → sg-db:5432`; NACL `10.20.8.0/21`; Flow Logs `ACTIVE` | Verified |
| **N5** | Bastion-free SSM & S3 Gateway VPCE | `vpce-0c49214804567802d` (`pl-6ca54005`); **0 SSH port 22 rules** | Verified |
| **N6** | VPC Block Public Access | Account `block-bidirectional` + scoped VPC exclusion `allow-bidirectional` | Verified |
| **N8** | Dual-stack IPv6 & EIGW | `::/0 → eigw-06d05b43689813c1d` on private-app; zero DB internet routes | Verified |

---

## Architecture Highlights

### Track 1 — Identity & Access Control
- **Role-Based Workforce Access (I2):** Nine IAM users hold zero direct policies and assume five scoped roles (`Rahbar-CTO-Role`, `Rahbar-Developer-Role`, `Rahbar-Contractor-Role`, `Rahbar-Finance-Role`, `Rahbar-Auditor-Role`) adapted around AWS Free Plan SCP `p-1ok9f07m`.
- **Workload Identity Without Static Keys (I3):** Separate EC2-trusted roles and instance profiles (`notes-api`, `tasks-api`, `nightly-reconciliation`) generated via `for_each` over `locals` with `jsonencode()` prefix-scoped S3 policies (`s3:ListBucket` separated from object-level `GetObject`/`PutObject`).
- **ABAC Squad Isolation (I5):** Single policy enforces `${aws:PrincipalTag/Squad} == ${aws:ResourceTag/Squad}` backed by explicit `Deny` statements on `iam:TagUser` and `ec2:CreateTags`.
- **Zero-Downtime Offboarding & Hardening (I7/I8):** Contractor revocation is isolated to human trust policies, keeping running workload identities uninterrupted.

### Track 2 — VPC Networking & Perimeter Security
- **Multi-AZ Tiered Layout (N1–N2):** `10.20.0.0/16` segmented into `public` (`10.20.0–2.0/24`), `private-app` (`10.20.10–12.0/24`), and `isolated-db` (`10.20.20–22.0/24`) across three AZs.
- **Defense-in-Depth (N3–N5):** Stateful SG-to-SG chaining (`alb → app:8080 → db:5432`), stateless DB NACL restricting port `5432` and ephemeral ports to `10.20.8.0/21`, CloudWatch VPC Flow Logs (`/aws/vpc/rahbar-flow-logs`), SSM Session Manager replacing SSH bastions, and a free S3 Gateway Endpoint avoiding NAT data fees.
- **Guardrails & IPv6 Egress (N6, N8):** Account-level VPC Block Public Access (`block-bidirectional`) with a scoped exclusion strictly for `rahbar-vpc-main`, paired with a free Egress-Only Internet Gateway for outbound IPv6 from private app subnets.

---

## Known Deviations & Pending Live Checks

For full transparency, this lab distinguishes simulated/verified results from items restricted by the student account or awaiting Track 3 compute:

- **I2 Billing Test:** Original `billing:GetBillingData` returned `explicitDeny` under organization SCP `p-1ok9f07m`; matrix substituted `ce:GetCostForecast`. Original Billing console criterion remains unverified.
- **I2 MFA & Federation:** Per-user MFA enrollment, no-MFA CLI key denial test, and IAM Identity Center directory federation are documented as **not implemented** in this lab (see [`docs/track-1-I2-deviation-record.md`](./docs/track-1-I2-deviation-record.md)).
- **I1 Root MFA:** Saved evidence (`I1-evidence.md`) records `AccountMFAEnabled: 0` on the root account and `AccountAccessKeysPresent: 0`.
- **I3 Live EC2 Checks:** On-host IMDSv2 credential retrieval, expiration timestamps, cross-prefix denial from live EC2, and static credentials file audits remain pending until Track 3 EC2 workloads attach.

---

## Repository Structure

| Path | Status | Contents |
|---|---|---|
| `modules/` | 6 active, 5 planned | Active: `iam`, `workload-identity`, `squad-abac`, `access-review`, `iam-incidents`, `networking`. Planned Track 3: `compute`, `autoscaling`, `load-balancing`, `storage`, `backup`. |
| `environments/` | 6 active, 4 planned | Active: `identity`, `workload-identity`, `squad-abac`, `access-review`, `iam-incidents`, `networking`. Planned: `dev`, `staging`, `prod`, `disaster-recovery`. |
| `diagrams/` | 11 Mermaid + Draw.io | Multi-page [`full-architecture.drawio`](./diagrams/full-architecture.drawio) plus 11 task-level `.mmd` diagrams. |
| `evidence/` | Populated | Saved AWS CLI outputs, policy JSONs, CSV matrices, and Terraform state snapshots for I1–I8 and N1–N8. |
| `tasks/` | Populated (T1/T2) | Per-task design docs, build/test/teardown scripts, and master interview Q&A. |
| `docs/` | Partial | I2 design decisions & deviation record; additional design docs planned. |
| `dev-notes.md` | Populated | Evidence-derived engineering lab log, SCP notes, and Track 3 checklist. |

---

## Quick Start

### View the Architecture Diagram
Open [`diagrams/full-architecture.drawio`](./diagrams/full-architecture.drawio) in [diagrams.net](https://app.diagrams.net/) or the VS Code **Draw.io Integration** extension to switch across the **Overview**, **IAM**, and **VPC** tabs.

### Inspect & Run Terraform (Read-Only / Lab Account)
Each active module is applied from its corresponding directory under `environments/`:

```bash
# Example: inspect networking plan
cd environments/networking
terraform init
terraform plan

# Run task verification matrices (requires configured AWS CLI profile)
bash tasks/track-1-iam/I2/test-matrix.sh
bash tasks/track-1-iam/I3/test-policy-matrix.sh
bash tasks/track-1-iam/I5/test-abac-matrix.sh
```

### Run the Interactive Console Locally
```bash
npm install
npm run dev
# Opens http://localhost:3000 with HCL Analyzer, Concept Guide, Diagrams & Evidence Explorer
```

---

## License & Notes
Lab notes and chronological milestones derived from saved AWS CLI evidence are maintained in [`dev-notes.md`](./dev-notes.md). All IAM roles and VPC resources reflect a single-account AWS learning lab in `ap-southeast-2` and should be reviewed with MFA enforcement and Identity Center before production adoption.

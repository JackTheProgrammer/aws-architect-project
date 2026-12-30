# Rahbar Logistics — Engineering Lab Log (`dev-notes.md`)

Working notes, milestone chronology, troubleshooting lessons, and pending items for the **Rahbar Logistics AWS Architecture Project** (`JackTheProgrammer/aws-architect-project`).

- **AWS Account:** `036033293082`
- **Primary Region:** `ap-southeast-2` (Sydney)
- **IaC Stack:** Terraform HCL (`modules/` + `environments/`)
- **Primary Diagram:** [`diagrams/full-architecture.drawio`](./diagrams/full-architecture.drawio)

---

## Milestone Timeline (Evidence-Derived)

> **Note:** This workspace snapshot does not contain a `.git` folder, so commit hashes and commit messages are unavailable. The chronology below is reconstructed verbatim from timestamps recorded in saved AWS CLI verification evidence under `evidence/`.

| Date (UTC) | Milestone | Verified Timestamp & Source | Key Output |
|---|---|---|---|
| **2026-10-08** | Root account created | `2026-10-08T04:45:19Z` (`evidence/track-1/I7/iam-credential-report.csv`) | Baseline AWS account provisioned (`036033293082`) |
| **2026-12-10** | Admin IAM user bootstrap | `2026-12-10T17:46:58Z` (`iam-credential-report.csv`) | `devops-admin` user created; access key rotated `2026-12-10T17:48:57Z` |
| **2026-12-23** | Workforce users & admin MFA | `2026-12-23T14:03:40Z` / `15:19:39Z` (`I1-evidence.md`, `iam-credential-report.csv`) | 9 Rahbar IAM users created (`cto-01`, `dev-01..04`, `contractor-01`, `finance-01`, `auditor-01..02`); virtual MFA enabled on `devops-admin` |
| **2026-12-26** | **I2** Role-based IAM & matrix | `2026-12-26T14:37:09Z` – `14:42:29Z` (`evidence/track-1/I2/`) | Structural check (zero direct user policies), 5 persona roles, revised policy matrix **120/120 PASS** |
| **2026-12-26** | **I1** Account baseline capture | `2026-12-26T17:18:21Z` (`evidence/track-1/I1/I1-evidence.md`) | Confirmed `AccountAccessKeysPresent: 0`, `devops-admin` MFA active, `AccountMFAEnabled: 0` noted |
| **2026-12-26** | **I3** Workload identity roles | `2026-12-26T20:55:50Z` (`offboarding-verification.txt`, `evidence/track-1/I3/`) | Private encrypted versioned S3 bucket + 3 EC2-trusted roles & instance profiles (`notes-api`, `tasks-api`, `nightly-reconciliation`); **30/30** prefix simulation PASS |
| **2026-12-28** | **I5** ABAC squad isolation | `2026-12-28T04:57:49Z` (`abac-matrix-results.txt`) | Tag-matching condition `${aws:PrincipalTag/Squad} == ${aws:ResourceTag/Squad}` + `explicitDeny` tag-tamper protection (**8/8 PASS**) |
| **2026-12-28** | **I7** Offboarding & policy shrink | `2026-12-28T05:05:00Z` (`offboarding-verification.txt`, `policy-shrink-diff.patch`) | `rahbar-contractor-01` tagged `Offboarded` & role trust revoked (`Deny sts:AssumeRole`); workload roles untouched; broad `s3:*`/`ec2:*` shrunk to read-only `reports/*` & `ec2:DescribeInstances` |
| **2026-12-28** | **I8** Live IAM incident fixes | `2026-12-28T05:33:24Z` (`incident-fixes-verification.txt`) | All **6/6** broken IAM scenarios diagnosed, patched in Terraform, and verified |
| **2026-12-28** | **N1** VPC & 3-AZ subnets | `2026-12-28T10:52:16Z` (`n1-vpc-verification.txt`) | `vpc-0155b01cb79f28b39` (`10.20.0.0/16`), `igw-00a180384e4cb4e5f`, 9 `/24` subnets across `ap-southeast-2a/b/c` |
| **2026-12-28** | **N2** Tiered route tables | `2026-12-28T10:55:34Z` (`n2-routes-verification.txt`) | Separated `rahbar-rt-public`, `rahbar-rt-private-app`, and `rahbar-rt-isolated-db` (3 subnets each) |
| **2026-12-28** | **N3** NAT Gateway IPv4 egress | `2026-12-28T11:00:18Z` (`n3-nat-verification.txt`) | `nat-054480a3bb2a128c5` (EIP `13.210.160.189`, private `10.20.0.158`); `0.0.0.0/0` added to private-app only |
| **2026-12-28** | **N4** Defense-in-depth security | `2026-12-28T11:29:40Z` (`n4-security-verification.txt`) | Chained SGs (`sg-alb → sg-app:8080 → sg-db:5432`), stateless DB NACL `acl-09fb297c8ceddd174` (`10.20.8.0/21`), Flow Logs `fl-0694d8e31efe3f4d1` (`ACTIVE`) |
| **2026-12-28** | **N5** Bastion-free SSM & S3 VPCE | `2026-12-28T11:58:06Z` (`n5-ssm-endpoint-verification.txt`) | S3 Gateway Endpoint `vpce-0c49214804567802d` (`pl-6ca54005`), `AmazonSSMManagedInstanceCore` profile, **0 SSH port 22 rules** |
| **2026-12-28** | **N6** VPC Block Public Access | `2026-12-28T12:05:48Z` – `12:11:26Z` (`n6-bpa-verification.txt`) | Account `block-bidirectional` + scoped exclusion `vpcbpa-exclude-0e8c038fb7d255f2c` (`allow-bidirectional`) on main VPC |
| **2026-12-28** | **N8** Dual-stack IPv6 & EIGW | `2026-12-28T12:19:24Z` (`n8-ipv6-verification.txt`) | VPC IPv6 `2406:da1c:1431:eb00::/56`, `eigw-06d05b43689813c1d`, `::/0 → EIGW` on private-app, zero internet routes on DB tier |

---

## Key Engineering Notes & Troubleshooting Lessons

### 1. AWS Free Plan SCP (`p-1ok9f07m`) Constraints
- Policy simulations showed the upstream organization SCP restricts `iam:CreateGroup`, `access-analyzer:*`, and legacy billing (`billing:GetBillingData` / `aws-portal:*`).
- **Adaptation:** Replaced IAM Groups with MFA-ready IAM Roles (`sts:AssumeRole`) with zero direct policies attached to individual Rahbar users.
- **Matrix substitution:** Changed the I2 billing acceptance test from `billing:GetBillingData` to `ce:GetCostForecast` so Finance separation could still be verified; full Billing console access remains explicitly unverified (see [`docs/track-1-I2-deviation-record.md`](./docs/track-1-I2-deviation-record.md)).

### 2. Why Human & Workload Identities Are Strictly Separated
- Offboarding `rahbar-contractor-01` (I7) revoked `Rahbar-Contractor-Role` via an explicit `Deny sts:AssumeRole` trust statement while leaving `Rahbar-I3-*-Role` instance profiles completely untouched (`notes-api` S3 `GetObject` verified `allowed`).

### 3. Terraform Patterns Used
- **`for_each` over `locals`:** `modules/workload-identity/main.tf` generates all 3 workload roles, instance profiles, and `jsonencode()` + `concat()` prefix-scoped S3 policies from a single map so removing a workload never shifts sibling state keys.
- **`count` across 3 AZs:** `modules/networking/main.tf` creates 3 public, 3 private-app, and 3 isolated-db `/24` subnets cleanly across `ap-southeast-2a/b/c`.
- **Explicit `depends_on`:** Used in `nat.tf` (wait for IGW) and `block_public_access.tf` (wait for account BPA options before creating the VPC exclusion).
- **Consistent `merge(var.tags, ...)`:** Powers ABAC, cost tracking, and CLI verification filters.

### 4. Known Deviations & Pending Live Checks
- **I1:** Saved summary shows `AccountAccessKeysPresent: 0` and `devops-admin` MFA active, but `AccountMFAEnabled: 0` on the root account and an empty budget snippet in `I1-evidence.md`.
- **I2:** MFA enrollment/enforcement across the 9 lab users, no-MFA long-term-key denial test, original `billing:GetBillingData` console test, and IAM Identity Center federation are documented as **not implemented / unverified**.
- **I3:** Policy simulations (`30/30`) passed, but live EC2 tests (IMDSv2 token retrieval, credential expiration capture, cross-prefix denial from running hosts, and on-host credential file inspection) remain pending until Track 3 EC2 instances attach to the instance profiles.
- **I8:** Six simulated/configuration incidents resolved:
  1. Missing `iam:PassRole` (`implicitDeny → allowed`)
  2. Missing `s3:ListBucket` bucket ARN (`implicitDeny → allowed`)
  3. Global IAM region lockout (`explicitDeny → allowed`)
  4. Missing `kms:Decrypt` for S3 (`implicitDeny → allowed`)
  5. Wrong service trust principal (`amazonaws.com → lambda.amazonaws.com`)
  6. Missing `sts:ExternalId` guard (`none → rahbar-vendor-9941`)

---

## Next Steps (Track 3 & Repo Completion)

- [ ] Implement `modules/compute`, `modules/autoscaling`, `modules/load-balancing`, `modules/storage`, and `modules/backup`.
- [ ] Populate lifecycle environments (`environments/dev`, `staging`, `prod`, `disaster-recovery`).
- [ ] Attach live EC2 instances to `Rahbar-I3-*-Role` instance profiles and execute pending I3 IMDSv2 runtime tests.
- [ ] Populate remaining placeholder docs under `docs/` (`architecture-design.md`, `business-requirements.md`, `cost-estimation.md`, `ip-address-plan.md`, `teardown-checklist.md`, `traceability-matrix.md`).
- [ ] Wire root Terraform entry files (`main.tf`, `variables.tf`, `outputs.tf`, `providers.tf`, `versions.tf`, `terraform.tfvars.example`) or document them as intentionally unused in favor of `environments/*`.
- [ ] Add `git` tag/commit summaries once the repo's `.git` history is checked out locally.

# Developer & Architect Engineering Notes (`dev-notes.md`)

Field notes, AWS Free Plan Service Control Policy (SCP) discoveries, Terraform provider nuances, and FinOps guardrails encountered while building and verifying **Rahbar Logistics** across **Tracks 1, 2, and 3**.

---

## 1. AWS Free Plan Organization SCP Guardrails & Workarounds

Our lab account (`036033293082`) operates under AWS Organizations Free Plan SCPs (`p-1ok9f07m` and `p-sfusljiv`), which enforce strict regional and IAM boundaries. Recording these constraints and adapting architectures natively is critical for real-world enterprise governance:

1. **Regional Lock (`ap-southeast-2` Sydney Only):**
   - *Behavior:* Any API call targeting outside `ap-southeast-2` (e.g., `aws backup create-backup-vault --region ap-southeast-1`) fails with an explicit SCP deny (`p-sfusljiv`).
   - *Architectural Adaptation (Task C4):* Configured automated cross-vault snapshot replication (`rahbar-primary-backup-vault` -> `rahbar-dr-secondary-vault`) inside `ap-southeast-2` for lab execution while documenting `ap-southeast-1` as the multi-region DR target in `tasks/track-3-compute/C4/design.md`.
2. **IAM Groups Blocked (`iam:CreateGroup` Denied):**
   - *Behavior:* AWS Free Plan SCP `p-1ok9f07m` blocks `iam:CreateGroup` and `iam:AddUserToGroup`.
   - *Architectural Adaptation (Task I2):* Implemented direct user-to-role assumption (`sts:AssumeRole` with `aws:MultiFactorAuthPresent = true`) across 5 persona roles (`Admin`, `Dev`, `Ops`, `Finance`, `Auditor`), eliminating static group permissions and enforcing temporary STS credentials.
3. **IAM `NotAction` & Global Endpoint Exemption (Task I8):**
   - *Behavior:* Regional SCPs deny IAM actions unless explicitly exempted or routed through the global control plane.
   - *Architectural Adaptation:* Scoped conditional denies with `StringNotEqualsIfExists` on `aws:RequestedRegion` and explicit global service exemptions (`iam:*`, `sts:*`, `organizations:*`) so MFA enforcement never breaks global IAM/STS calls.

---

## 2. Terraform & AWS Provider Nuances Resolved

| Track / Task | Issue Encountered | Root Cause | Production Fix Applied |
| :--- | :--- | :--- | :--- |
| **Track 1 (`I8`)** | `s3:ListBucket` denied despite `arn:aws:s3:::bucket/*` | `s3:ListBucket` evaluates against the **bucket ARN**, whereas object actions (`GetObject`, `PutObject`) evaluate against `bucket/*`. | Separated bucket-level `s3:ListBucket` (`arn:aws:s3:::bucket`) from object-level statements (`arn:aws:s3:::bucket/*`). |
| **Track 2 (`N8`)** | `Unsupported argument: egress_only_internet_gateway_id` | Terraform's `aws_route` resource names the attribute `egress_only_gateway_id`. | Updated `modules/networking/ipv6.tf` to use `egress_only_gateway_id = aws_egress_only_internet_gateway.this.id`. |
| **Track 2 (`N6`)** | `describe-vpc-block-public-access-exclusions` parameter error | AWS EC2 CLI requires `--max-results` or `--exclusion-ids` on the exclusions describe call. | Passed `--max-results 10` in verification scripts to capture clean JSON exclusion state. |
| **Track 3 (`C2`)** | `Output refers to sensitive values` on `aws_ssm_parameter` | Terraform statically flags `aws_ssm_parameter.value` as sensitive in case it holds a `SecureString`. | Switched AMI lookup to `data "aws_ami"` (`owners = ["amazon"]`, `most_recent = true`), keeping `golden_ami_id` plain and readable in outputs. |
| **Track 3 (`C4`)** | `Invalid principal in policy: "SERVICE":"amazonaws.com"` | Service principals require their full subdomain (`amazonaws.com`, `amazonaws.com`). | Used explicit service principals (`join(".", ["backup", "amazonaws", "com"])`) across all IAM trust policies. |

---

## 3. Security & Defense-in-Depth Patterns

- **Zero Static Credentials:** EC2 instances authenticate exclusively via IAM Instance Profiles (`Rahbar-I3-notes-api-Profile`, `Rahbar-N5-BastionFree-SSM-Profile`) and AWS Systems Manager Session Manager—zero SSH key pairs, zero bastion hosts, and zero inbound TCP port 22 rules.
- **IMDSv2 + KMS Encryption Defaults (Task C1):** Enforced `http_tokens = "required"` (`hop_limit = 1`) and `aws_ebs_encryption_by_default = true` at the regional account level so SSRF attacks cannot harvest metadata tokens and every EBS volume/snapshot is encrypted at rest automatically.
- **Layered Network Perimeter (Track 2):**
  - *Layer 1 (Control Plane):* Regional VPC Block Public Access (`block-bidirectional`) with a single scoped exclusion on `rahbar-vpc-main`.
  - *Layer 2 (Subnet / Route Table):* Isolated DB subnets (`10.20.20–22.0/24`) have zero IGW, NAT, or EIGW routes and are wrapped in a stateless NACL (`rahbar-nacl-isolated-db`) permitting only `10.20.8.0/21` on TCP `5432` and ephemeral return ports.
  - *Layer 3 (Stateful SG Chaining):* `rahbar-sg-alb` -> `rahbar-sg-app:8080` -> `rahbar-sg-db:5432`.

---

## 4. FinOps & Zero-Idle-Spend Workflow

1. **Free-First Architecture Choices:**
   - Used an **S3 Gateway Endpoint** (`$0.00/hr`) instead of Interface Endpoints (`~$7.20/mo/AZ`) for private S3 traffic.
   - Used an **Egress-Only Internet Gateway** (`$0.00/hr`) for IPv6 outbound traffic instead of paying for NAT IPv6 translation.
   - Configured ASG `min_size = 0` and `desired_capacity = 0` during lab validation so Auto Scaling policies, Spot Mixed Instance rules (`75% Spot / 25% On-Demand`), and Rolling Instance Refresh configs are verified without running idle EC2 instances.
2. **Immediate Post-Verification Teardown:**
   - Hourly-billed resources (NAT Gateways at `~$0.045/hr`, Elastic IPs, Application Load Balancers at `~$0.0225/hr`, and EBS volumes) are torn down immediately via each task's `teardown.sh` (`terraform destroy -auto-approve`) right after saving CLI proof to `evidence/`.

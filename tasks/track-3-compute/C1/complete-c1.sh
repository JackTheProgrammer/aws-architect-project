#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

REGION=$(aws configure get region || echo "ap-southeast-2")
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"

MODULE="$ROOT/modules/compute"
ENV="$ROOT/environments/compute"
TASK="$ROOT/tasks/track-3-compute/C1"
EVIDENCE="$ROOT/evidence/track-3/C1"

exec > >(tee "$EVIDENCE/workflow.log") 2>&1

echo "======================================================"
echo "RAHBAR C1 — IMDSV2 & DEFAULT EBS ENCRYPTION BASELINE"
echo "======================================================"
echo "Account: $ACCOUNT_ID | Region: $REGION"
echo

# 1. MODULE: modules/compute (C1 Account-Wide EC2 Hardening Defaults)
cat > "$MODULE/variables.tf" <<'TF'
variable "aws_region" {
  description = "Primary AWS region."
  type        = string
  default     = "ap-southeast-2"
}

variable "tags" {
  description = "Common resource tags."
  type        = map(string)
  default     = {}
}
TF

cat > "$MODULE/main.tf" <<'TF'
# 1. Enforce Default EBS Encryption across the entire region
resource "aws_ebs_encryption_by_default" "this" {
  enabled = true
}

# 2. Enforce IMDSv2 (http_tokens = required) as account default for new EC2 instances
resource "aws_ec2_instance_metadata_defaults" "this" {
  http_tokens                 = "required"
  http_put_response_hop_limit = 1
  http_endpoint               = "enabled"
}
TF

cat > "$MODULE/outputs.tf" <<'TF'
output "ebs_encryption_by_default" {
  value = aws_ebs_encryption_by_default.this.enabled
}

output "imds_v2_default_tokens" {
  value = aws_ec2_instance_metadata_defaults.this.http_tokens
}
TF

cat > "$MODULE/README.md" <<'MD'
# Compute, Storage & Scaling Module — Rahbar Logistics

Implements hardened EC2 defaults (IMDSv2 + Default EBS Encryption), Launch Templates,
`gp3` EBS volumes, AWS Backup cross-region DR, Auto Scaling with Spot mix, and ALB Canary routing.
MD

# 2. ENVIRONMENT: environments/compute
cat > "$ENV/versions.tf" <<'TF'
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}
TF

cat > "$ENV/providers.tf" <<'TF'
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "aws-architect-project"
      Track       = "track-3"
      Task        = "C1"
      ManagedBy   = "Terraform"
      Environment = "lab"
    }
  }
}
TF

cat > "$ENV/variables.tf" <<'TF'
variable "aws_region" {
  type    = string
  default = "ap-southeast-2"
}
TF

cat > "$ENV/main.tf" <<'TF'
module "compute" {
  source     = "../../modules/compute"
  aws_region = var.aws_region

  tags = {
    Project = "aws-architect-project"
    Track   = "track-3"
    Task    = "C1"
  }
}
TF

cat > "$ENV/outputs.tf" <<'TF'
output "ebs_encryption_by_default" {
  value = module.compute.ebs_encryption_by_default
}

output "imds_v2_default_tokens" {
  value = module.compute.imds_v2_default_tokens
}
TF

cat > "$ENV/terraform.tfvars" <<TFVARS
aws_region = "$REGION"
TFVARS

# 3. Apply & Capture Live Verification Evidence
echo "1. Applying Account-Wide IMDSv2 & Default EBS Encryption..."
terraform -chdir="$ENV" init -input=false
terraform -chdir="$ENV" validate
terraform -chdir="$ENV" apply -auto-approve

terraform -chdir="$ENV" state list > "$EVIDENCE/terraform-state-list.txt"
terraform -chdir="$ENV" output > "$EVIDENCE/terraform-outputs.txt"

{
  echo "======================================================================"
  echo "Rahbar Logistics - Track 3 / Task C1 Compute Hardening Baseline Proof"
  echo "Account: $ACCOUNT_ID | Region: $REGION"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "======================================================================"
  echo ""
  echo "1. Default EBS Encryption Status:"
  aws ec2 get-ebs-encryption-by-default --output json

  echo ""
  echo "2. Default EBS KMS Key:"
  aws ec2 get-ebs-default-kms-key-id --output json

  echo ""
  echo "3. Account-Level EC2 IMDSv2 Metadata Defaults:"
  aws ec2 get-instance-metadata-defaults --output json
} | tee "$EVIDENCE/c1-hardening-verification.txt" "$TASK/evidence-c1.txt"

# 4. Generate Design Doc, Diagram, Build & Teardown
cat > "$TASK/design.md" <<'MD'
# Task C1 — Architecture Decision Record: Compute Hardening Baseline

## 1. Context & Problem
Unencrypted EBS snapshots and IMDSv1 SSRF vulnerabilities are two of the most common cloud compute security breaches. Rahbar Logistics requires regional guardrails so every newly launched EC2 instance and EBS volume is hardened automatically.

## 2. Architecture Decisions
- **Default Regional EBS Encryption (`aws_ebs_encryption_by_default`):** Ensures all new EBS volumes and snapshots are encrypted at rest with AWS KMS (`alias/aws/ebs`) without requiring per-volume developer flags.
- **Account-Wide IMDSv2 Enforcement (`aws_ec2_instance_metadata_defaults`):** Enforces `http_tokens = "required"` and `http_put_response_hop_limit = 1` across the region so EC2 metadata credentials require session-oriented PUT tokens and cannot be stolen via SSRF or forwarded across container bridges.
MD

cat > "$ROOT/diagrams/track-3-C1-hardening.mmd" <<'MMD'
flowchart LR
    EC2["Any New EC2 Launch"] --> IMDS["IMDSv2 Enforced\n(http_tokens=required, hop=1)"]
    EC2 --> EBS["EBS Volume Created"] --> KMS["Encrypted at Rest\n(Default Regional KMS Key)"]
MMD

cat > "$TASK/build.sh" <<'SH'
#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
terraform -chdir="$ROOT/environments/compute" apply -auto-approve
SH

cat > "$TASK/teardown.sh" <<'SH'
#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
terraform -chdir="$ROOT/environments/compute" destroy -auto-approve
SH

chmod +x "$TASK/build.sh" "$TASK/teardown.sh"

echo
echo "======================================================"
echo "C1 ONE-SHOT WORKFLOW COMPLETED SUCCESSFULLY!"
echo "======================================================"

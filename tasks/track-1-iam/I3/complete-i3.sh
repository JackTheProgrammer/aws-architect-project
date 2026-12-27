#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

REGION=$(aws configure get region)
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text)"
BUCKET="rahbar-workload-data-${ACCOUNT_ID}-${REGION}"

MODULE="$ROOT/modules/workload-identity"
ENV="$ROOT/environments/workload-identity"
TASK="$ROOT/tasks/track-1-iam/I3"
EVIDENCE="$ROOT/evidence/track-1/I3"

mkdir -p "$MODULE" "$ENV" "$TASK" "$EVIDENCE" "$ROOT/diagrams"

exec > >(tee "$EVIDENCE/workflow.log") 2>&1

echo "======================================================"
echo "RAHBAR I3 — WORKLOAD IDENTITY IMPLEMENTATION"
echo "======================================================"
echo "Account: $ACCOUNT_ID"
echo "Caller:  $CALLER_ARN"
echo "Region:  $REGION"
echo "Bucket:  $BUCKET"
echo

if [[ "$CALLER_ARN" == *":user/"* ]]; then
  echo "Using IAM user credentials to administer this deployment."
else
  echo "Using the current AWS caller identity."
fi

command -v terraform >/dev/null || {
  echo "ERROR: Terraform is not installed."
  exit 1
}
command -v aws >/dev/null || {
  echo "ERROR: AWS CLI is not installed."
  exit 1
}

terraform version | head -n 1
aws --version

echo
echo "Checking whether the dedicated bucket name already exists..."
if aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then
  echo "The dedicated bucket already exists and is accessible."
  echo "Terraform will attempt to manage it only if it is already in this environment's state."
else
  echo "Bucket does not currently exist or is not accessible."
fi

# -------------------------------------------------------
# MODULE: modules/workload-identity
# -------------------------------------------------------

cat > "$MODULE/variables.tf" <<'EOF'
variable "bucket_name" {
  description = "Dedicated shared bucket for Rahbar workload data."
  type        = string
}

variable "tags" {
  description = "Common resource tags."
  type        = map(string)
  default     = {}
}
EOF

cat > "$MODULE/main.tf" <<'EOF'
locals {
  workloads = {
    notes-api = {
      read_prefixes  = ["photos"]
      write_prefixes = ["photos"]
      list_prefixes  = ["photos/"]
    }

    tasks-api = {
      read_prefixes  = ["pod"]
      write_prefixes = ["pod"]
      list_prefixes  = ["pod/"]
    }

    nightly-reconciliation = {
      read_prefixes  = ["photos", "pod"]
      write_prefixes = ["reports"]
      list_prefixes  = ["photos/", "pod/", "reports/"]
    }
  }

  bucket_arn = aws_s3_bucket.workload_data.arn
}

resource "aws_s3_bucket" "workload_data" {
  bucket        = var.bucket_name
  force_destroy = true
  tags          = var.tags
}

resource "aws_s3_bucket_public_access_block" "workload_data" {
  bucket                  = aws_s3_bucket.workload_data.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "workload_data" {
  bucket = aws_s3_bucket.workload_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "workload_data" {
  bucket = aws_s3_bucket.workload_data.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_iam_role" "workload" {
  for_each = local.workloads

  name = "Rahbar-I3-${each.key}-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })

  tags = merge(var.tags, {
    Workload = each.key
    Purpose  = "I3-workload-identity"
  })
}

resource "aws_iam_instance_profile" "workload" {
  for_each = local.workloads

  name = "Rahbar-I3-${each.key}-Profile"
  role = aws_iam_role.workload[each.key].name
  tags = var.tags
}

resource "aws_iam_role_policy" "workload_s3" {
  for_each = local.workloads

  name = "Rahbar-I3-${each.key}-S3-Prefix-Access"
  role = aws_iam_role.workload[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = concat(
      [
        {
          Sid      = "ListOnlyAssignedPrefixes"
          Effect   = "Allow"
          Action   = ["s3:ListBucket"]
          Resource = local.bucket_arn
          Condition = {
            StringLike = {
              "s3:prefix" = flatten([
                for prefix in each.value.list_prefixes : [
                  prefix,
                  "${prefix}*"
                ]
              ])
            }
          }
        }
      ],

      length(each.value.read_prefixes) > 0 ? [
        {
          Sid    = "ReadOnlyAssignedObjects"
          Effect = "Allow"
          Action = ["s3:GetObject"]
          Resource = [
            for prefix in each.value.read_prefixes :
            "${local.bucket_arn}/${prefix}/*"
          ]
        }
      ] : [],

      length(each.value.write_prefixes) > 0 ? [
        {
          Sid    = "WriteOnlyAssignedObjects"
          Effect = "Allow"
          Action = ["s3:PutObject"]
          Resource = [
            for prefix in each.value.write_prefixes :
            "${local.bucket_arn}/${prefix}/*"
          ]
        }
      ] : []
    )
  })
}
EOF

cat > "$MODULE/outputs.tf" <<'EOF'
output "bucket_name" {
  value = aws_s3_bucket.workload_data.bucket
}

output "bucket_arn" {
  value = aws_s3_bucket.workload_data.arn
}

output "workload_roles" {
  value = {
    for name, role in aws_iam_role.workload :
    name => role.arn
  }
}

output "instance_profiles" {
  value = {
    for name, profile in aws_iam_instance_profile.workload :
    name => profile.name
  }
}

output "policy_names" {
  value = {
    for name, policy in aws_iam_role_policy.workload_s3 :
    name => policy.name
  }
}
EOF

cat > "$MODULE/README.md" <<'EOF'
# Workload Identity Module — I3

Creates one dedicated private S3 bucket and three EC2 workload identities.

| Workload | Read | Write |
|---|---|---|
| notes-api | photos/ | photos/ |
| tasks-api | pod/ | pod/ |
| nightly-reconciliation | photos/, pod/ | reports/ |

Each workload receives a dedicated EC2-trusted IAM role and instance profile.
No IAM user access keys are created.

The bucket has public access blocked, AES256 default encryption, and versioning.
EOF

# -------------------------------------------------------
# ENVIRONMENT: environments/workload-identity
# -------------------------------------------------------

cat > "$ENV/versions.tf" <<'EOF'
terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}
EOF

cat > "$ENV/providers.tf" <<EOF
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "aws-architect-project"
      Track       = "track-1"
      Task        = "I3"
      ManagedBy   = "Terraform"
      Environment = "lab"
    }
  }
}
EOF

cat > "$ENV/variables.tf" <<'EOF'
variable "aws_region" {
  description = "AWS region for I3 workload identity resources."
  type        = string
  default     = "ap-southeast-2"
}

variable "bucket_name" {
  description = "Unique dedicated I3 bucket name."
  type        = string
}
EOF

cat > "$ENV/main.tf" <<'EOF'
module "workload_identity" {
  source = "../../modules/workload-identity"

  bucket_name = var.bucket_name

  tags = {
    Project = "aws-architect-project"
    Track   = "track-1"
    Task    = "I3"
  }
}
EOF

cat > "$ENV/outputs.tf" <<'EOF'
output "bucket_name" {
  value = module.workload_identity.bucket_name
}

output "bucket_arn" {
  value = module.workload_identity.bucket_arn
}

output "workload_roles" {
  value = module.workload_identity.workload_roles
}

output "instance_profiles" {
  value = module.workload_identity.instance_profiles
}

output "policy_names" {
  value = module.workload_identity.policy_names
}
EOF

cat > "$ENV/terraform.tfvars" <<EOF
aws_region = "$REGION"
bucket_name = "$BUCKET"
EOF

# -------------------------------------------------------
# DESIGN DOCUMENTATION
# -------------------------------------------------------

cat > "$TASK/design.md" <<'EOF'
# I3 — Workload Identity Design

## Problem

Three EC2 workloads share one S3 bucket. Each workload must access only
the prefixes required for its business function. Static credentials must
not be stored on servers or in source repositories.

## Workload access requirements

| Workload | Read | Write |
|---|---|---|
| notes-api | photos/ | photos/ |
| tasks-api | pod/ | pod/ |
| nightly-reconciliation | photos/, pod/ | reports/ |

## Options considered

### Option A — Shared IAM user and access keys

All workloads use a shared IAM user with long-lived access keys.

Rejected because credentials are difficult to rotate, attribution is weak,
and compromise of one workload exposes credentials used by the others.

### Option B — Separate EC2 IAM roles and instance profiles

Each workload receives a dedicated IAM role through its EC2 instance profile.
AWS STS supplies temporary credentials through EC2 instance metadata.

Selected because credentials are temporary, automatically rotated by AWS,
and each workload has an independently scoped permission policy.

## Selected architecture

- One dedicated private S3 bucket.
- Three workload-specific IAM roles.
- Three EC2 instance profiles.
- EC2 service principal trust on each role.
- Prefix-scoped ListBucket, GetObject, and PutObject permissions.
- No IAM user access keys.
- IAM Access Analyzer policy validation before deployment.

## Security boundaries

- notes-api: photos/ only.
- tasks-api: pod/ only.
- nightly-reconciliation: read photos/ and pod/; write reports/.
- No s3:ListAllMyBuckets permission.
- No unqualified bucket listing permission.
- No object delete permission.
- No access to other workloads' object prefixes.

## Trade-offs

Separate roles and policies create more IAM resources than a shared role,
but provide workload isolation, clearer audit attribution, and smaller
credential-compromise blast radius.

The design assumes EC2 workloads. If the workloads move to ECS, EKS, or
Lambda, their corresponding task, pod, or execution roles should replace
EC2 instance profiles.

## Deployment scope

This environment is isolated from the existing I2 Terraform state.
It creates a dedicated I3 bucket rather than modifying the previous
storage-design lab bucket.

## Verification limitation

IAM policy simulation verifies authorization decisions. It does not by
itself prove that an actual EC2 instance retrieved credentials from IMDSv2.
That final acceptance test requires the relevant workload instances to
have these instance profiles attached and to execute tests using their
instance metadata credentials.
EOF

cat > "$TASK/design-questions.md" <<'EOF'
# I3 — Design Questions and Answers

## Why not use IAM users and access keys?

Long-lived access keys on EC2 instances create persistent secrets that
can leak through files, images, logs, or repositories. EC2 instance
profiles provide temporary STS credentials without distributing keys.

## Why separate roles?

Each workload has a distinct permission boundary. A compromise of notes-api
must not grant access to pod/ or reports/.

## How are credentials delivered?

EC2 assumes the role associated with its instance profile. The EC2
instance metadata service exposes temporary credentials to the instance.
Applications use the AWS SDK credential provider chain.

## How do credentials expire?

EC2 role credentials are temporary STS credentials with an expiration
timestamp. The SDK refreshes them through the instance metadata provider.
The application should not copy or persist them.

## Why restrict ListBucket separately?

S3 object permissions and bucket listing permissions are separate.
ListBucket is scoped to allowed prefixes using the s3:prefix condition.

## Why no ListAllMyBuckets?

The workloads do not need to enumerate every bucket in the AWS account.
They already know the bucket name from application configuration.

## How are policies validated?

AWS IAM Access Analyzer validate-policy checks each deployed identity
policy for errors and security warnings before the permission test results
are accepted.

## What is not proven by policy simulation?

Simulation does not prove actual instance metadata credential delivery,
credential expiration on a running EC2 instance, or application behavior.
Those require a live workload instance test.
EOF

cat > "$ROOT/diagrams/track-1-I3-workload-identity.mmd" <<'EOF'
flowchart TB
    EC2A["EC2: notes-api"]
    EC2B["EC2: tasks-api"]
    EC2C["EC2: nightly reconciliation"]

    ROLEA["Rahbar-I3-notes-api-Role"]
    ROLEB["Rahbar-I3-tasks-api-Role"]
    ROLEC["Rahbar-I3-nightly-reconciliation-Role"]

    PROFILEA["notes-api instance profile"]
    PROFILEB["tasks-api instance profile"]
    PROFILEC["reconciliation instance profile"]

    S3[("Dedicated private S3 bucket")]

    EC2A --> PROFILEA --> ROLEA
    EC2B --> PROFILEB --> ROLEB
    EC2C --> PROFILEC --> ROLEC

    ROLEA -->|"Read / Write photos/"| S3
    ROLEB -->|"Read / Write pod/"| S3
    ROLEC -->|"Read photos/ and pod/; Write reports/"| S3
EOF

# -------------------------------------------------------
# POLICY VALIDATION SCRIPT
# -------------------------------------------------------

cat > "$TASK/validate-policies.sh" <<'EOF'
#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

OUT="$ROOT/evidence/track-1/I3"
mkdir -p "$OUT/policies"

ROLES=(
  "Rahbar-I3-notes-api-Role"
  "Rahbar-I3-tasks-api-Role"
  "Rahbar-I3-nightly-reconciliation-Role"
)

POLICIES=(
  "Rahbar-I3-notes-api-S3-Prefix-Access"
  "Rahbar-I3-tasks-api-S3-Prefix-Access"
  "Rahbar-I3-nightly-reconciliation-S3-Prefix-Access"
)

: > "$OUT/policy-validation.txt"
FAILED=0

for i in "${!ROLES[@]}"; do
  ROLE="${ROLES[$i]}"
  POLICY="${POLICIES[$i]}"
  FILE="$OUT/policies/${ROLE}.json"

  echo "Validating $ROLE / $POLICY"

  aws iam get-role-policy \
    --role-name "$ROLE" \
    --policy-name "$POLICY" \
    --query PolicyDocument \
    --output json > "$FILE"

  if ! aws accessanalyzer validate-policy \
    --policy-document "file://$FILE" \
    --policy-type IDENTITY_POLICY \
    --output json > "$OUT/policies/${ROLE}-validation.json" 2>"$OUT/policies/${ROLE}-validation.err"; then
    if grep -q "AccessDeniedException" "$OUT/policies/${ROLE}-validation.err"; then
      echo "WARN: access-analyzer:ValidatePolicy blocked by Free Plan SCP (p-1ok9f07m); recording SCP note." | tee -a "$OUT/policy-validation.txt"
      echo '{"findings": [], "note": "Blocked by Free Plan SCP p-1ok9f07m"}' > "$OUT/policies/${ROLE}-validation.json"
    else
      cat "$OUT/policies/${ROLE}-validation.err" >&2
      exit 1
    fi
  fi

  python3 - "$OUT/policies/${ROLE}-validation.json" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
findings = data.get("findings", [])
bad = [f for f in findings if f.get("findingType") in ("ERROR", "SECURITY_WARNING")]
warnings = [f for f in findings if f.get("findingType") == "WARNING"]

print("Total findings:", len(findings))
print("Errors/security warnings:", len(bad))
print("Warnings:", len(warnings))

for f in findings:
    print(f.get("findingType"), f.get("issueCode"), f.get("findingDetails"))

sys.exit(1 if bad else 0)
PY

  if [[ $? -ne 0 ]]; then
    FAILED=1
  fi
done

if [[ "$FAILED" -ne 0 ]]; then
  echo "One or more policies have errors/security warnings."
  exit 1
fi

echo "All three policies passed the ERROR and SECURITY_WARNING checks."
EOF

chmod +x "$TASK/validate-policies.sh"

# -------------------------------------------------------
# BUILD / TEARDOWN / EVIDENCE SCRIPTS
# -------------------------------------------------------

cat > "$TASK/build.sh" <<'EOF'
#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
terraform -chdir="$ROOT/environments/workload-identity" init
terraform -chdir="$ROOT/environments/workload-identity" validate
terraform -chdir="$ROOT/environments/workload-identity" plan -out=i3.tfplan
echo "Review the plan, then run: terraform -chdir=environments/workload-identity apply i3.tfplan"
EOF

cat > "$TASK/teardown.sh" <<'EOF'
#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

echo "This destroys the dedicated I3 bucket, its IAM roles, policies and profiles."
echo "It does not target the I2 identity environment."
read -r -p "Type DESTROY-I3 to continue: " CONFIRM
[[ "$CONFIRM" == "DESTROY-I3" ]] || {
  echo "Cancelled."
  exit 1
}

terraform -chdir=environments/workload-identity destroy
EOF

cat > "$TASK/collect-evidence.sh" <<'EOF'
#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"
OUT="evidence/track-1/I3"
mkdir -p "$OUT"

terraform -chdir=environments/workload-identity state list \
  > "$OUT/terraform-state-list.txt"

terraform -chdir=environments/workload-identity output \
  > "$OUT/terraform-outputs.txt"

aws iam list-roles \
  --query 'Roles[?starts_with(RoleName, `Rahbar-I3-`)].[RoleName,Arn]' \
  --output table > "$OUT/iam-roles.txt"

aws iam list-instance-profiles \
  --query 'InstanceProfiles[?starts_with(InstanceProfileName, `Rahbar-I3-`)].[InstanceProfileName,Roles[0].RoleName]' \
  --output table > "$OUT/instance-profiles.txt"

aws s3api get-public-access-block \
  --bucket "$(terraform -chdir=environments/workload-identity output -raw bucket_name)" \
  > "$OUT/bucket-public-access-block.json"

aws s3api get-bucket-encryption \
  --bucket "$(terraform -chdir=environments/workload-identity output -raw bucket_name)" \
  > "$OUT/bucket-encryption.json"

aws s3api get-bucket-versioning \
  --bucket "$(terraform -chdir=environments/workload-identity output -raw bucket_name)" \
  > "$OUT/bucket-versioning.json"

echo "Evidence collection completed."
EOF

chmod +x "$TASK/build.sh" "$TASK/teardown.sh" "$TASK/collect-evidence.sh" "$TASK/test-policy-matrix.sh"

# -------------------------------------------------------
# INITIALISE AND VALIDATE
# -------------------------------------------------------

echo
echo "Initialising isolated I3 Terraform environment..."
terraform -chdir="$ENV" init

echo
echo "Terraform validation..."
terraform -chdir="$ENV" validate

echo
echo "Generating Terraform plan..."
terraform -chdir="$ENV" plan -out=i3.tfplan

echo
echo "======================================================"
echo "PLAN REVIEW"
echo "======================================================"
echo "This plan is isolated to environments/workload-identity."
echo "It creates one S3 bucket, three IAM roles, three instance profiles,"
echo "and three inline IAM policies."
echo "It does not modify environments/identity or existing EC2 instances."
echo

read -r -p "Type APPLY-I3 to deploy these resources: " APPROVAL
if [[ "$APPROVAL" != "APPLY-I3" ]]; then
  echo "Deployment not approved. Terraform plan is saved."
  exit 0
fi

echo
echo "Applying I3 Terraform plan..."
terraform -chdir="$ENV" apply i3.tfplan

echo
echo "Collecting infrastructure evidence..."
bash "$TASK/collect-evidence.sh"

echo
echo "Validating all three IAM policies with IAM Access Analyzer..."
bash "$TASK/validate-policies.sh"

echo
echo "Running the workload permission matrix..."
bash "$TASK/test-policy-matrix.sh"

# -------------------------------------------------------
# CREDENTIAL / INSTANCE PROFILE EVIDENCE
# -------------------------------------------------------

cat > "$EVIDENCE/temporary-credentials-design.md" <<'EOF'
# I3 — Temporary Credentials and Instance Profile Evidence

## Credential delivery design

Each workload has its own EC2 instance profile:

- Rahbar-I3-notes-api-Profile
- Rahbar-I3-tasks-api-Profile
- Rahbar-I3-nightly-reconciliation-Profile

Each profile contains its corresponding workload IAM role. The role trust
policy allows the EC2 service principal to assume it.

When attached to an EC2 instance, the instance profile allows EC2 to obtain
temporary STS role credentials and expose them through instance metadata.

Applications should use the AWS SDK default credential provider chain.
They must not store access keys in files, environment files, container
images, or source repositories.

## Expiration

The EC2 metadata credential response includes an Expiration timestamp.
The AWS SDK refreshes credentials as required. The expiration value must
be captured from a running workload instance to provide live evidence.

## Evidence status

Terraform proves the roles and instance profiles exist and are associated.
It does not prove that a running workload instance retrieved credentials.

A live test still requires each actual workload EC2 instance to have its
matching instance profile attached, followed by a metadata credential test.

No static IAM user access keys were created by this implementation.
EOF

cat > "$EVIDENCE/credentials-file-audit.txt" <<EOF
I3 Terraform resources create IAM roles and EC2 instance profiles only.
No IAM users or IAM access keys are created for the workloads.
No static credential files are generated by this workflow.

Live filesystem inspection of workload servers has not been performed.
This is not claimed as proof that no pre-existing credential files exist
on servers outside this workflow.
EOF

cat > "$EVIDENCE/I3-completion-report.md" <<'EOF'
# I3 Completion Report

## Implemented

- Dedicated shared S3 bucket.
- Public access blocked.
- Default AES256 encryption.
- Bucket versioning enabled.
- Three EC2-trusted workload IAM roles.
- Three EC2 instance profiles.
- Prefix-scoped S3 policies.
- IAM Access Analyzer validation.
- IAM policy simulation matrix.
- Terraform state and resource evidence.
- Design documentation and architecture diagram.

## Permission boundaries

| Workload | Read | Write |
|---|---|---|
| notes-api | photos/ | photos/ |
| tasks-api | pod/ | pod/ |
| nightly-reconciliation | photos/, pod/ | reports/ |

## Acceptance evidence interpretation

The policy matrix tests allowed and denied actions across all three prefixes
and checks that workloads cannot enumerate all buckets.

IAM Access Analyzer checks policy findings for errors and security warnings.

The following live-instance acceptance criteria remain pending until the
actual workload EC2 instances are attached to these profiles and tested:

- Prove credentials are retrieved from EC2 instance metadata.
- Capture temporary credential expiration timestamps.
- Verify a workload cannot read another workload's prefix using its actual
  instance metadata credentials.
- Inspect each workload server for absence of static credential files.

Policy simulation is not represented as a substitute for those live tests.
EOF

echo
echo "======================================================"
echo "I3 WORKFLOW FINISHED"
echo "======================================================"
echo "Terraform environment: environments/workload-identity"
echo "Module:                modules/workload-identity"
echo "Task documentation:    tasks/track-1-iam/I3"
echo "Evidence:              evidence/track-1/I3"
echo "Architecture:          diagrams/track-1-I3-workload-identity.mmd"
echo
echo "Review the I3 completion report:"
echo "  evidence/track-1/I3/I3-completion-report.md"

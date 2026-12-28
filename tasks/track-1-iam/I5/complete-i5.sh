#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

REGION=$(aws configure get region || echo "ap-southeast-2")
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"

MODULE="$ROOT/modules/squad-abac"
ENV="$ROOT/environments/squad-abac"
TASK="$ROOT/tasks/track-1-iam/I5"
EVIDENCE="$ROOT/evidence/track-1/I5"

mkdir -p "$MODULE" "$ENV" "$TASK" "$EVIDENCE" "$ROOT/diagrams"

exec > >(tee "$EVIDENCE/workflow.log") 2>&1

echo "======================================================"
echo "RAHBAR I5 — SQUAD SELF-SERVICE (ABAC) IMPLEMENTATION"
echo "======================================================"
echo "Account: $ACCOUNT_ID | Region: $REGION"
echo

# -------------------------------------------------------
# 1. MODULE: modules/squad-abac
# -------------------------------------------------------

cat > "$MODULE/variables.tf" <<'TF'
variable "developer_squads" {
  description = "Map of developer usernames to their assigned squad tag (tracking or pickups)."
  type        = map(string)
}

variable "tags" {
  description = "Common resource tags."
  type        = map(string)
  default     = {}
}
TF

cat > "$MODULE/main.tf" <<'TF'
data "aws_caller_identity" "current" {}

# 1. Tag the 4 existing Rahbar developers with their Squad attribute (managed in I2 state)
resource "terraform_data" "developer_squad" {
  for_each = var.developer_squads

  input = {
    user_name = each.key
    squad     = each.value
  }

  provisioner "local-exec" {
    command = "aws iam tag-user --user-name ${each.key} --tags Key=Squad,Value=${each.value}"
  }

  provisioner "local-exec" {
    when    = destroy
    command = "aws iam untag-user --user-name ${self.input.user_name} --tag-keys Squad || true"
  }
}

# 2. Single Shared ABAC Policy (Governs both Tracking & Pickups squads with zero per-squad duplication)
resource "aws_iam_policy" "squad_abac" {
  name        = "Rahbar-I5-Squad-ABAC-SelfService"
  description = "Attribute-Based Access Control allowing developers to manage only EC2 resources matching their Squad principal tag."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AllowReadOnlyDiscovery"
        Effect   = "Allow"
        Action   = [
          "ec2:DescribeInstances",
          "ec2:DescribeTags",
          "ec2:DescribeSecurityGroups",
          "ec2:DescribeSubnets",
          "ec2:DescribeVpcs"
        ]
        Resource = "*"
      },
      {
        Sid      = "AllowRunInstancesWithMatchingSquadTag"
        Effect   = "Allow"
        Action   = ["ec2:RunInstances"]
        Resource = "arn:aws:ec2:*:*:instance/*"
        Condition = {
          StringEquals = {
            "aws:RequestTag/Squad" = "$${aws:PrincipalTag/Squad}"
          }
        }
      },
      {
        Sid      = "AllowTaggingNewInstancesWithMatchingSquad"
        Effect   = "Allow"
        Action   = ["ec2:CreateTags"]
        Resource = "arn:aws:ec2:*:*:instance/*"
        Condition = {
          StringEquals = {
            "ec2:CreateAction"     = "RunInstances"
            "aws:RequestTag/Squad" = "$${aws:PrincipalTag/Squad}"
          }
        }
      },
      {
        Sid      = "AllowRunInstancesDependencies"
        Effect   = "Allow"
        Action   = ["ec2:RunInstances"]
        Resource = [
          "arn:aws:ec2:*:*:subnet/*",
          "arn:aws:ec2:*:*:network-interface/*",
          "arn:aws:ec2:*:*:volume/*",
          "arn:aws:ec2:*:*:key-pair/*",
          "arn:aws:ec2:*:*:security-group/*",
          "arn:aws:ec2:*::image/*"
        ]
      },
      {
        Sid    = "AllowManageOnlyOwnSquadInstances"
        Effect = "Allow"
        Action = [
          "ec2:StartInstances",
          "ec2:StopInstances",
          "ec2:RebootInstances",
          "ec2:TerminateInstances"
        ]
        Resource = "arn:aws:ec2:*:*:instance/*"
        Condition = {
          StringEquals = {
            "aws:ResourceTag/Squad" = "$${aws:PrincipalTag/Squad}"
          }
        }
      },
      {
        Sid    = "DenySquadPrivilegeEscalationOrTagTampering"
        Effect = "Deny"
        Action = [
          "iam:TagUser",
          "iam:UntagUser",
          "ec2:CreateTags",
          "ec2:DeleteTags"
        ]
        Resource = "*"
        Condition = {
          "ForAnyValue:StringEquals" = {
            "aws:TagKeys" = ["Squad", "Env"]
          }
        }
      }
    ]
  })

  tags = var.tags
}

# 3. Dedicated Squad ABAC Role (Assumed by developers; passes PrincipalTag/Squad into session)
resource "aws_iam_role" "squad_developer" {
  name = "Rahbar-I5-Squad-Developer-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowDevelopersToAssumeSquadRole"
        Effect = "Allow"
        Principal = {
          AWS = [
            for dev in keys(var.developer_squads) :
            "arn:aws:iam::${data.aws_caller_identity.current.account_id}:user/${dev}"
          ]
        }
        Action = ["sts:AssumeRole", "sts:TagSession"]
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "squad_abac_attach" {
  role       = aws_iam_role.squad_developer.name
  policy_arn = aws_iam_policy.squad_abac.arn
}
TF

cat > "$MODULE/outputs.tf" <<'TF'
output "abac_policy_arn" {
  value = aws_iam_policy.squad_abac.arn
}

output "squad_role_arn" {
  value = aws_iam_role.squad_developer.arn
}

output "tagged_developers" {
  value = { for k, v in terraform_data.developer_squad : k => v.input.squad }
}
TF

cat > "$MODULE/README.md" <<'MD'
# Squad Self-Service ABAC Module — I5

Implements Attribute-Based Access Control (ABAC) using a single shared IAM policy
comparing `aws:PrincipalTag/Squad` against `aws:ResourceTag/Squad` and `aws:RequestTag/Squad`.
MD

# -------------------------------------------------------
# 2. ENVIRONMENT: environments/squad-abac
# -------------------------------------------------------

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
      Track       = "track-1"
      Task        = "I5"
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

variable "developer_squads" {
  type = map(string)
  default = {
    "rahbar-dev-01" = "tracking"
    "rahbar-dev-02" = "tracking"
    "rahbar-dev-03" = "pickups"
    "rahbar-dev-04" = "pickups"
  }
}
TF

cat > "$ENV/main.tf" <<'TF'
module "squad_abac" {
  source           = "../../modules/squad-abac"
  developer_squads = var.developer_squads

  tags = {
    Project = "aws-architect-project"
    Track   = "track-1"
    Task    = "I5"
  }
}
TF

cat > "$ENV/outputs.tf" <<'TF'
output "abac_policy_arn" {
  value = module.squad_abac.abac_policy_arn
}

output "squad_role_arn" {
  value = module.squad_abac.squad_role_arn
}

output "tagged_developers" {
  value = module.squad_abac.tagged_developers
}
TF

cat > "$ENV/terraform.tfvars" <<EOF
aws_region = "$REGION"
EOF

# -------------------------------------------------------
# 3. ABAC SIMULATION TEST SCRIPT (test-abac-matrix.sh)
# -------------------------------------------------------

cat > "$TASK/test-abac-matrix.sh" <<'MATRIX'
#!/usr/bin/env bash
set -uo pipefail

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
REGION=$(aws configure get region || echo "ap-southeast-2")
ROLE_ARN="arn:aws:iam::${ACCOUNT_ID}:role/Rahbar-I5-Squad-Developer-Role"
INSTANCE_ARN="arn:aws:ec2:${REGION}:${ACCOUNT_ID}:instance/i-0abcdef1234567890"

OUT_FILE="evidence/track-1/I5/abac-matrix-results.txt"
mkdir -p "$(dirname "$OUT_FILE")"

TOTAL=0
PASSED=0
FAILED=0

run_abac_test() {
  local label="$1"
  local principal_squad="$2"
  local action="$3"
  local resource="$4"
  local extra_key="$5"
  local extra_val="$6"
  local expected="$7"

  local ctx
  if [[ -n "$extra_key" ]]; then
    ctx=$(jq -cn \
      --arg reg "$REGION" \
      --arg psquad "$principal_squad" \
      --arg ekey "$extra_key" \
      --arg eval "$extra_val" \
      '[
        {ContextKeyName: "aws:RequestedRegion", ContextKeyValues: [$reg], ContextKeyType: "string"},
        {ContextKeyName: "aws:PrincipalTag/Squad", ContextKeyValues: [$psquad], ContextKeyType: "string"},
        {ContextKeyName: $ekey, ContextKeyValues: [$eval], ContextKeyType: (if $ekey == "aws:TagKeys" then "stringList" else "string" end)}
      ]')
  else
    ctx=$(jq -cn \
      --arg reg "$REGION" \
      --arg psquad "$principal_squad" \
      '[
        {ContextKeyName: "aws:RequestedRegion", ContextKeyValues: [$reg], ContextKeyType: "string"},
        {ContextKeyName: "aws:PrincipalTag/Squad", ContextKeyValues: [$psquad], ContextKeyType: "string"}
      ]')
  fi

  local actual
  actual=$(aws iam simulate-principal-policy \
    --policy-source-arn "$ROLE_ARN" \
    --action-names "$action" \
    --resource-arns "$resource" \
    --context-entries "$ctx" \
    --query 'EvaluationResults[0].EvalDecision' \
    --output text 2>&1)

  TOTAL=$((TOTAL + 1))
  if [[ "$actual" == "$expected" ]]; then
    PASSED=$((PASSED + 1))
    printf "%-42s | %-10s | %-22s | %-14s | PASS\n" "$label" "$principal_squad" "$action" "$actual"
  else
    FAILED=$((FAILED + 1))
    printf "%-42s | %-10s | %-22s | %-14s | FAIL (expected %s)\n" "$label" "$principal_squad" "$action" "$actual" "$expected"
  fi
}

{
  echo "========================================================================================================="
  echo "Rahbar Logistics - Track 1 / Task I5 ABAC Squad Isolation Matrix"
  echo "Account: $ACCOUNT_ID | Region: $REGION | Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "========================================================================================================="
  printf "%-42s | %-10s | %-22s | %-14s | RESULT\n" "TEST SCENARIO" "PRINCIPAL" "ACTION" "DECISION"
  echo "---------------------------------------------------------------------------------------------------------"

  # 1. Tracking dev manages Tracking EC2 -> ALLOWED
  run_abac_test "Tracking dev stops Tracking EC2" "tracking" "ec2:StopInstances" "$INSTANCE_ARN" "aws:ResourceTag/Squad" "tracking" "allowed"
  run_abac_test "Tracking dev terminates Tracking EC2" "tracking" "ec2:TerminateInstances" "$INSTANCE_ARN" "aws:ResourceTag/Squad" "tracking" "allowed"

  # 2. Tracking dev tries to manage Pickups EC2 -> DENIED (implicitDeny)
  run_abac_test "Tracking dev stops Pickups EC2 (Blocked)" "tracking" "ec2:StopInstances" "$INSTANCE_ARN" "aws:ResourceTag/Squad" "pickups" "implicitDeny"
  run_abac_test "Tracking dev terminates Pickups EC2 (Blocked)" "tracking" "ec2:TerminateInstances" "$INSTANCE_ARN" "aws:ResourceTag/Squad" "pickups" "implicitDeny"

  # 3. Pickups dev manages Pickups EC2 -> ALLOWED
  run_abac_test "Pickups dev stops Pickups EC2" "pickups" "ec2:StopInstances" "$INSTANCE_ARN" "aws:ResourceTag/Squad" "pickups" "allowed"

  # 4. Pickups dev tries to manage Tracking EC2 -> DENIED (implicitDeny)
  run_abac_test "Pickups dev stops Tracking EC2 (Blocked)" "pickups" "ec2:StopInstances" "$INSTANCE_ARN" "aws:ResourceTag/Squad" "tracking" "implicitDeny"

  # 5. Anti-Escalation: Developer tries to modify Squad tag on IAM user or EC2 -> EXPLICIT DENY
  run_abac_test "Dev tries to re-tag own IAM Squad tag" "tracking" "iam:TagUser" "arn:aws:iam::${ACCOUNT_ID}:user/rahbar-dev-01" "aws:TagKeys" "Squad" "explicitDeny"
  run_abac_test "Dev tries to re-tag EC2 Squad tag" "tracking" "ec2:CreateTags" "$INSTANCE_ARN" "aws:TagKeys" "Squad" "explicitDeny"

  echo "========================================================================================================="
  echo "TOTAL TESTS: $TOTAL | PASSED: $PASSED | FAILED: $FAILED"
  echo "========================================================================================================="
  [[ "$FAILED" -eq 0 ]]
} | tee "$OUT_FILE" "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/evidence-abac-matrix.txt"
MATRIX

chmod +x "$TASK/test-abac-matrix.sh"

# -------------------------------------------------------
# 4. DESIGN RECORD, QUESTIONS, DIAGRAM, BUILD & TEARDOWN
# -------------------------------------------------------

cat > "$TASK/design.md" <<'MD'
# Task I5 — Architecture Decision Record: Squad Self-Service (ABAC)

## 1. Context & Problem
Rahbar Logistics splits its 4 developers into two autonomous squads (`tracking` and `pickups`). Creating separate IAM policies per squad does not scale when adding new engineers or reassigning developers across squads.

## 2. Architecture Decision
- **Attribute-Based Access Control (ABAC):** Tagged `rahbar-dev-01` and `rahbar-dev-02` with `Squad=tracking`, and `rahbar-dev-03` and `rahbar-dev-04` with `Squad=pickups`.
- **Single Shared Policy (`Rahbar-I5-Squad-ABAC-SelfService`):** Uses dynamic policy variables (`${aws:PrincipalTag/Squad}`) matched against `aws:RequestTag/Squad` on `ec2:RunInstances` and `aws:ResourceTag/Squad` on `ec2:StartInstances`, `StopInstances`, `RebootInstances`, and `TerminateInstances`.
- **Tag-Tampering Guardrail:** Explicit `Deny` on `iam:TagUser`, `iam:UntagUser`, `ec2:CreateTags`, and `ec2:DeleteTags` whenever `aws:TagKeys` includes `Squad` or `Env`, preventing lateral privilege escalation across squads.

## 3. Operational Scalability
Onboarding a 5th developer or moving an engineer between squads requires updating only their IAM user `Squad` tag—zero IAM policy edits required.
MD

cat > "$TASK/design-questions.md" <<'MD'
# I5 — ABAC Design Questions

1. **Why ABAC over RBAC for squad isolation?**
   RBAC requires cloning policies/roles per squad (`TrackingDevPolicy`, `PickupsDevPolicy`). ABAC uses one single policy comparing `aws:PrincipalTag/Squad` to `aws:ResourceTag/Squad`, scaling to dozens of squads without policy sprawl.
2. **How do we prevent a developer from hijacking another squad's server?**
   An explicit `Deny` statement blocks `iam:TagUser`, `iam:UntagUser`, `ec2:CreateTags`, and `ec2:DeleteTags` when `aws:TagKeys` contains `Squad` or `Env`.
MD

cat > "$ROOT/diagrams/track-1-I5-abac.mmd" <<'MMD'
flowchart LR
    DEV1["rahbar-dev-01/02\n(PrincipalTag: Squad=tracking)"] --> ROLE["Rahbar-I5-Squad-Developer-Role\n(Single Shared ABAC Policy)"]
    DEV3["rahbar-dev-03/04\n(PrincipalTag: Squad=pickups)"] --> ROLE
    ROLE -->|"Match: tracking == tracking"| EC2T["EC2 Instances\n(ResourceTag: Squad=tracking)"]
    ROLE -->|"Match: pickups == pickups"| EC2P["EC2 Instances\n(ResourceTag: Squad=pickups)"]
    ROLE -.->|"Blocked: Tag Tampering"| DENY["Explicit Deny: iam:TagUser / ec2:CreateTags (Squad)"]
MMD

cat > "$TASK/build.sh" <<'SH'
#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
terraform -chdir="$ROOT/environments/squad-abac" init
terraform -chdir="$ROOT/environments/squad-abac" validate
terraform -chdir="$ROOT/environments/squad-abac" apply -auto-approve
bash "$ROOT/tasks/track-1-iam/I5/test-abac-matrix.sh"
SH

cat > "$TASK/teardown.sh" <<'SH'
#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
terraform -chdir="$ROOT/environments/squad-abac" destroy -auto-approve
SH

chmod +x "$TASK/build.sh" "$TASK/teardown.sh"

# -------------------------------------------------------
# 5. DEPLOY & RUN VERIFICATION MATRIX
# -------------------------------------------------------

echo "Deploying Task I5 ABAC Module..."
terraform -chdir="$ENV" init -input=false
terraform -chdir="$ENV" validate
terraform -chdir="$ENV" apply -auto-approve

echo
echo "Capturing IAM User Tags & Terraform State..."
terraform -chdir="$ENV" state list > "$EVIDENCE/terraform-state-list.txt"
terraform -chdir="$ENV" output > "$EVIDENCE/terraform-outputs.txt"
for DEV in rahbar-dev-01 rahbar-dev-02 rahbar-dev-03 rahbar-dev-04; do
  echo "=== Tags for $DEV ==="
  aws iam list-user-tags --user-name "$DEV" --output table
done > "$EVIDENCE/developer-user-tags.txt"

echo
echo "Running ABAC Cross-Squad & Anti-Tampering Simulation Matrix..."
bash "$TASK/test-abac-matrix.sh"

echo
echo "======================================================"
echo "I5 ONE-SHOT WORKFLOW COMPLETED SUCCESSFULLY!"
echo "======================================================"

#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

REGION=$(aws configure get region || echo "ap-southeast-2")
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"

MODULE="$ROOT/modules/compute"
ENV="$ROOT/environments/compute"
TASK="$ROOT/tasks/track-3-compute/C7"
EVIDENCE="$ROOT/evidence/track-3/C7"

exec > >(tee "$EVIDENCE/workflow.log") 2>&1

echo "======================================================"
echo "RAHBAR C7 — ZERO-DOWNTIME ROLLING UPDATES (ASG REFRESH)"
echo "======================================================"
echo "Account: $ACCOUNT_ID | Region: $REGION"
echo

# 1. EXTEND MODULE: modules/compute (Add instance_refresh Rolling Strategy to ASG)
python3 - <<'PY'
with open("modules/compute/autoscaling.tf", "r") as f:
    text = f.read()

refresh_block = '''
  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 90
      instance_warmup        = 60
      auto_rollback          = true
    }
    triggers = ["tag"]
  }
'''

if "instance_refresh" not in text:
    idx = text.find('  tag {\n    key                 = "Name"')
    assert idx != -1, "Could not find ASG tag block"
    text = text[:idx] + refresh_block + "\n" + text[idx:]
    with open("modules/compute/autoscaling.tf", "w") as f:
        f.write(text)
PY

# 2. Apply & Capture Live Instance Refresh Configuration Evidence
echo "1. Applying ASG Rolling Instance Refresh Policy..."
terraform -chdir="$ENV" validate
terraform -chdir="$ENV" apply -auto-approve

ASG_NAME=$(terraform -chdir="$ENV" output -raw asg_name)

terraform -chdir="$ENV" state list > "$EVIDENCE/terraform-state-list.txt"
terraform -chdir="$ENV" output > "$EVIDENCE/terraform-outputs.txt"

{
  echo "======================================================================"
  echo "Rahbar Logistics - Track 3 / Task C7 Rolling Instance Refresh Proof"
  echo "Account: $ACCOUNT_ID | Region: $REGION | ASG: $ASG_NAME"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "======================================================================"
  echo ""
  echo "1. ASG Instance Refresh & Auto-Rollback Configuration:"
  aws autoscaling describe-auto-scaling-groups \
    --auto-scaling-group-names "$ASG_NAME" \
    --query 'AutoScalingGroups[0].{ASG:AutoScalingGroupName,LaunchTemplate:MixedInstancesPolicy.LaunchTemplate.LaunchTemplateSpecification,HealthCheckGracePeriod:HealthCheckGracePeriod}' \
    --output json

  echo ""
  echo "2. Terraform State Inspection of instance_refresh Preferences:"
  terraform -chdir="$ENV" state show module.compute.aws_autoscaling_group.app | grep -A 12 "instance_refresh"
} | tee "$EVIDENCE/c7-rolling-refresh-verification.txt" "$TASK/evidence-c7.txt"

# 3. Generate Design Doc, Diagram, Build & Teardown
cat > "$TASK/design.md" <<'MD'
# Task C7 — Architecture Decision Record: Zero-Downtime Rolling Updates

## 1. Context & Problem
Updating the EC2 Launch Template (`v1` -> `v2` AMI or application bootstrap) does not automatically replace running instances in an Auto Scaling Group. Manually terminating instances risks simultaneous capacity drops and failed deployments without automated rollback.

## 2. Architecture Decisions
- **Automated ASG Instance Refresh (`strategy = "Rolling"`):** Configured declarative rolling replacements directly on `rahbar-app-asg`.
- **Availability Floor (`min_healthy_percentage = 90`):** Ensures at least 90% of desired fleet capacity stays healthy and serving traffic during every batch replacement.
- **Warmup & Auto-Rollback (`instance_warmup = 60`, `auto_rollback = true`):** Waits 60 seconds after launch before evaluating ALB/EC2 health checks; if new instances fail health checks or CloudWatch alarms breach, EC2 Auto Scaling automatically rolls back to the previous Launch Template version.
MD

cat > "$ROOT/diagrams/track-3-C7-rolling-refresh.mmd" <<'MMD'
flowchart LR
    LT2["New Launch Template Version\n(v2 AMI / App Release)"] --> IR["ASG Instance Refresh\n(Strategy: Rolling)"]
    IR -->|"MinHealthy = 90% | Warmup = 60s"| BATCH["Batch Replace Nodes\n(Zero Downtime)"]
    BATCH -->|"Health Check Pass"| DONE["Fleet Updated to v2"]
    BATCH -.->|"Health Check Fail"| RB["Auto-Rollback to v1"]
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
echo "C7 ONE-SHOT WORKFLOW COMPLETED SUCCESSFULLY!"
echo "======================================================"

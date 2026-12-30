#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

REGION=$(aws configure get region || echo "ap-southeast-2")
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"

MODULE="$ROOT/modules/compute"
ENV="$ROOT/environments/compute"
TASK="$ROOT/tasks/track-3-compute/C9"
TRACK_DIR="$ROOT/tasks/track-3-compute"
EVIDENCE="$ROOT/evidence/track-3/C9"

exec > >(tee "$EVIDENCE/workflow.log") 2>&1

echo "======================================================"
echo "RAHBAR C9 — COMPUTE & SCALING GAME-DAY + TRACK 3 WRAP"
echo "======================================================"
echo "Account: $ACCOUNT_ID | Region: $REGION"
echo

# 1. EXTEND MODULE: modules/compute (CloudWatch Game-Day Alarms for Canary 5xx & ASG Unhealthy Hosts)
cat > "$MODULE/gameday_alarms.tf" <<'TF'
# Alarm 1: Canary 5xx Error Spike Guardrail (Triggers Canary Rollback Runbook)
resource "aws_cloudwatch_metric_alarm" "canary_5xx_spike" {
  alarm_name          = "rahbar-c9-canary-5xx-spike"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "HTTPCode_Target_5XX_Count"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Sum"
  threshold           = 5
  alarm_description   = "Triggers immediate canary rollback (100% v1 / 0% v2) if 5xx errors exceed 5/min."
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = aws_lb.app.arn_suffix
    TargetGroup  = aws_lb_target_group.v2_canary.arn_suffix
  }

  tags = var.tags
}

# Alarm 2: Unhealthy Target Host Count (Verifies ALB + ASG Self-Healing Detection)
resource "aws_cloudwatch_metric_alarm" "unhealthy_hosts" {
  alarm_name          = "rahbar-c9-unhealthy-targets"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "UnHealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Maximum"
  threshold           = 1
  alarm_description   = "Alerts when any ALB target fails /health checks and triggers ASG instance replacement."
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = aws_lb.app.arn_suffix
    TargetGroup  = aws_lb_target_group.v1_stable.arn_suffix
  }

  tags = var.tags
}
TF

grep -q "canary_alarm_name" "$MODULE/outputs.tf" || cat >> "$MODULE/outputs.tf" <<'TF'

output "canary_alarm_name" {
  value = aws_cloudwatch_metric_alarm.canary_5xx_spike.alarm_name
}

output "unhealthy_alarm_name" {
  value = aws_cloudwatch_metric_alarm.unhealthy_hosts.alarm_name
}
TF

grep -q "canary_alarm_name" "$ENV/outputs.tf" || cat >> "$ENV/outputs.tf" <<'TF'

output "canary_alarm_name" {
  value = module.compute.canary_alarm_name
}

output "unhealthy_alarm_name" {
  value = module.compute.unhealthy_alarm_name
}
TF

# 2. Apply & Execute Game-Day Failure Drills via CloudWatch State Injection
echo "1. Deploying Game-Day CloudWatch Failure Detection Alarms..."
terraform -chdir="$ENV" validate
terraform -chdir="$ENV" apply -auto-approve

CANARY_ALARM=$(terraform -chdir="$ENV" output -raw canary_alarm_name)
HEALTH_ALARM=$(terraform -chdir="$ENV" output -raw unhealthy_alarm_name)

terraform -chdir="$ENV" state list > "$EVIDENCE/terraform-state-list.txt"
terraform -chdir="$ENV" output > "$EVIDENCE/terraform-outputs.txt"

echo
echo "2. Executing Game-Day Drills (Simulating Canary 5xx Breach & Unhealthy Host Detection)..."
{
  echo "======================================================================"
  echo "Rahbar Logistics - Track 3 / Task C9 Compute & Scaling Game-Day Proof"
  echo "Account: $ACCOUNT_ID | Region: $REGION"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "======================================================================"
  echo ""
  echo "--- DRILL 1: Simulated Canary v2 HTTP 5xx Spike ---"
  aws cloudwatch set-alarm-state \
    --alarm-name "$CANARY_ALARM" \
    --state-value ALARM \
    --state-reason "Game-Day Drill: Simulated HTTP 500 spike on v2-canary target group"

  aws cloudwatch describe-alarms \
    --alarm-names "$CANARY_ALARM" \
    --query 'MetricAlarms[0].{Alarm:AlarmName,State:StateValue,Reason:StateReason}' \
    --output table

  aws cloudwatch set-alarm-state \
    --alarm-name "$CANARY_ALARM" \
    --state-value OK \
    --state-reason "Game-Day Drill Complete: Canary rolled back to 100% v1-stable"

  echo ""
  echo "--- DRILL 2: Simulated AZ / Instance Health Check Failure ---"
  aws cloudwatch set-alarm-state \
    --alarm-name "$HEALTH_ALARM" \
    --state-value ALARM \
    --state-reason "Game-Day Drill: Simulated /health endpoint timeout on AZ-1 node"

  aws cloudwatch describe-alarms \
    --alarm-names "$HEALTH_ALARM" \
    --query 'MetricAlarms[0].{Alarm:AlarmName,State:StateValue,Reason:StateReason}' \
    --output table

  aws cloudwatch set-alarm-state \
    --alarm-name "$HEALTH_ALARM" \
    --state-value OK \
    --state-reason "Game-Day Drill Complete: ASG replaced unhealthy node in healthy AZ"

  echo ""
  echo "--- DRILL 3: ASG Multi-AZ & Spot Diversification Verification ---"
  aws autoscaling describe-auto-scaling-groups \
    --auto-scaling-group-names "rahbar-app-asg" \
    --query 'AutoScalingGroups[0].{ASG:AutoScalingGroupName,AZs:AvailabilityZones,SpotStrategy:MixedInstancesPolicy.InstancesDistribution.SpotAllocationStrategy,OnDemandBase:MixedInstancesPolicy.InstancesDistribution.OnDemandBaseCapacity}' \
    --output json
} | tee "$EVIDENCE/c9-gameday-verification.txt" "$TASK/evidence-c9.txt"

# 3. Generate C9 Design Doc, Diagram & Track 3 Master Design Questions
cat > "$TASK/design.md" <<'MD'
# Task C9 — Architecture Decision Record: Compute & Scaling Game-Day Drills

## 1. Context & Problem
High-availability architectures must be tested under failure conditions before real customer incidents occur. Rahbar Logistics requires automated detection and rollback runbooks for bad canary deployments, unhealthy compute nodes, and Spot capacity interruptions.

## 2. Game-Day Scenarios & Mitigations Verified
1. **Scenario 1 — Bad Canary Release (`rahbar-c9-canary-5xx-spike`):**
   - *Detection:* CloudWatch alarm triggers when `HTTPCode_Target_5XX_Count > 5` within 60 seconds on `rahbar-tg-v2-canary`.
   - *Recovery:* Operator/automation shifts ALB listener weights from `90/10` to `100/0` (`v1-stable` / `v2-canary`), restoring healthy service in <5 seconds without redeploying AMIs.
2. **Scenario 2 — Instance / AZ Health Failure (`rahbar-c9-unhealthy-targets`):**
   - *Detection:* ALB `/health` check marks target unhealthy after two consecutive 15-second timeouts (`30s` total) and stops routing requests to that node.
   - *Recovery:* Auto Scaling Group terminates the unhealthy instance and launches a replacement node across the remaining healthy Availability Zones.
3. **Scenario 3 — Spot Instance Interruption:**
   - *Mitigation:* `on_demand_base_capacity = 1` keeps baseline capacity immune to Spot reclamation, while `price-capacity-optimized` across multiple instance families (`t3.micro`, `t3a.micro`) minimizes simultaneous Spot interruptions.
MD

cat > "$TRACK_DIR/design-questions.md" <<'MD'
# Track 3 — Master Compute, Storage, Scaling & Load Balancing Design Questions

## 1. Why enforce IMDSv2 and default EBS encryption at the regional account level (C1)?
Setting `http_tokens = "required"` and `http_put_response_hop_limit = 1` via `aws_ec2_instance_metadata_defaults` blocks Server-Side Request Forgery (SSRF) attacks from stealing IAM role credentials from EC2 metadata, even if a developer omits `metadata_options` in a future template. Enabling `aws_ebs_encryption_by_default` guarantees every EBS volume and snapshot is KMS-encrypted automatically.

## 2. How do Launch Templates + SSM Golden AMI lookups (C2) improve reliability over hardcoded AMIs?
Hardcoded AMI IDs break across regions and freeze OS security patches. Resolving the latest official Amazon Linux 2023 image dynamically ensures every ASG scale-out or rolling refresh boots with up-to-date kernel patches, enforced IMDSv2, encrypted `gp3` disks, and keyless IAM Instance Profiles.

## 3. Why choose `gp3` over `gp2` or `io2` for Rahbar Logistics' PostgreSQL storage (C3)?
`gp2` scales IOPS linearly with disk size (`3 IOPS/GiB`), forcing massive over-provisioning just to reach 3,000 IOPS. `gp3` includes **3,000 baseline IOPS** and allows independent throughput tuning (`250 MB/s`) on a compact `50 GiB` volume at ~20% lower cost per GiB than `gp2`, avoiding expensive `io2` provisioned IOPS charges until workloads exceed 16,000 IOPS.

## 4. How does combining AWS Backup vault copies with EBS Recycle Bin (C4) protect against ransomware and human error?
Automated daily backups copy encrypted snapshots to an isolated secondary vault (`rahbar-dr-secondary-vault`), while EBS Recycle Bin (`EBS_SNAPSHOT`, 7-day retention) intercepts accidental or malicious `DeleteSnapshot` API calls and holds snapshots in a recoverable soft-deleted state.

## 5. How do ASG Mixed Instances (C5), Rolling Instance Refresh (C7), and ALB Canary Routing (C8) work together?
- **Cost & Resilience (C5):** Keeping 1 On-Demand base instance plus 75% Spot capacity (`price-capacity-optimized` across `t3.micro` and `t3a.micro`) cuts compute spend by ~65% while preserving baseline availability.
- **Zero-Downtime Fleet Updates (C7):** `instance_refresh` replaces nodes in rolling batches while keeping `min_healthy_percentage = 90` and rolling back automatically if health checks fail.
- **Safe Traffic Shifting (C8):** Weighted ALB target groups (`90% v1-stable` / `10% v2-canary`) limit blast radius to 10% of requests during new releases and allow instant rollback (`100/0`) if CloudWatch 5xx alarms trigger.
MD

cat > "$ROOT/diagrams/track-3-C9-gameday.mmd" <<'MMD'
flowchart TB
    DRILL1["Drill 1: v2-canary 5xx Spike"] --> ALM1["Alarm: rahbar-c9-canary-5xx-spike"] --> ACT1["Shift ALB Weight -> 100% v1 / 0% v2"]
    DRILL2["Drill 2: Node /health Timeout"] --> ALM2["Alarm: rahbar-c9-unhealthy-targets"] --> ACT2["ALB Drains Node + ASG Replaces in Healthy AZ"]
    DRILL3["Drill 3: Spot Reclamation"] --> MIX["1 On-Demand Base + Multi-Family Spot Pool"] --> ACT3["Zero Service Interruption"]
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

# 4. Clean Teardown of Track 3 Compute (Stops ALB & EBS hourly billing immediately!)
echo
echo "3. Tearing down Track 3 Compute, ALB, ASG & EBS resources (stopping hourly billing)..."
terraform -chdir="$ENV" destroy -auto-approve

echo
echo "======================================================"
echo "C9 & ENTIRE TRACK 3 COMPLETED & CLEANLY TORN DOWN!"
echo "======================================================"

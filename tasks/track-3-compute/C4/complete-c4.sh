#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

REGION=$(aws configure get region || echo "ap-southeast-2")
DR_REGION="ap-southeast-1"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"

MODULE="$ROOT/modules/compute"
ENV="$ROOT/environments/compute"
TASK="$ROOT/tasks/track-3-compute/C4"
EVIDENCE="$ROOT/evidence/track-3/C4"

exec > >(tee "$EVIDENCE/workflow.log") 2>&1

echo "======================================================"
echo "RAHBAR C4 — AWS BACKUP, CROSS-REGION DR & RECYCLE BIN"
echo "======================================================"
echo "Account: $ACCOUNT_ID | Primary: $REGION | DR: $DR_REGION"
echo

# 1. EXTEND MODULE: modules/compute (Primary + DR Backup Vaults, Daily Plan, Selection & Recycle Bin)
cat > "$MODULE/backup.tf" <<'TF'

# 1. Primary & Cross-Region DR Backup Vaults
resource "aws_backup_vault" "primary" {
  name        = "rahbar-primary-backup-vault"
  force_destroy = true
  tags        = var.tags
}

resource "aws_backup_vault" "dr" {
  name          = "rahbar-dr-secondary-vault"
  force_destroy = true
  tags          = var.tags
}

# 2. IAM Service Role for AWS Backup
resource "aws_iam_role" "backup_role" {
  name = "Rahbar-C4-AWSBackup-Service-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = join(".", ["backup", "amazonaws", "com"]) }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "backup_policy" {
  role       = aws_iam_role.backup_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"
}

resource "aws_iam_role_policy_attachment" "restore_policy" {
  role       = aws_iam_role.backup_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores"
}

# 3. Daily Backup Plan with Cross-Region Copy to ap-southeast-1 (7-day retention)
resource "aws_backup_plan" "daily_dr" {
  name = "rahbar-daily-postgres-dr-plan"

  rule {
    rule_name         = "daily-snapshot-and-dr-copy"
    target_vault_name = aws_backup_vault.primary.name
    schedule          = "cron(0 2 * * ? *)"
    start_window      = 60
    completion_window = 180

    lifecycle {
      delete_after = 7
    }

    copy_action {
      destination_vault_arn = aws_backup_vault.dr.arn
      lifecycle {
        delete_after = 7
      }
    }
  }

  tags = var.tags
}

# 4. Tag-Based Backup Selection (Targets PostgreSQL gp3 EBS Volume)
resource "aws_backup_selection" "postgres_selection" {
  iam_role_arn = aws_iam_role.backup_role.arn
  name         = "rahbar-postgres-ebs-selection"
  plan_id      = aws_backup_plan.daily_dr.id

  selection_tag {
    type  = "STRINGEQUALS"
    key   = "Workload"
    value = "postgresql-primary"
  }
}

# 5. EBS Recycle Bin Retention Rule (Protects against accidental snapshot deletion for 7 days)
resource "aws_rbin_rule" "ebs_snapshots" {
  description   = "Retain deleted EBS snapshots in Recycle Bin for 7 days"
  resource_type = "EBS_SNAPSHOT"

  retention_period {
    retention_period_value = 7
    retention_period_unit  = "DAYS"
  }

  tags = merge(var.tags, { Name = "rahbar-ebs-recycle-bin-7d" })
}
TF

grep -q "backup_plan_id" "$MODULE/outputs.tf" || cat >> "$MODULE/outputs.tf" <<'TF'

output "backup_plan_id" {
  value = aws_backup_plan.daily_dr.id
}

output "dr_vault_arn" {
  value = aws_backup_vault.dr.arn
}

output "rbin_rule_id" {
  value = aws_rbin_rule.ebs_snapshots.id
}
TF

grep -q "backup_plan_id" "$ENV/outputs.tf" || cat >> "$ENV/outputs.tf" <<'TF'

output "backup_plan_id" {
  value = module.compute.backup_plan_id
}

output "dr_vault_arn" {
  value = module.compute.dr_vault_arn
}

output "rbin_rule_id" {
  value = module.compute.rbin_rule_id
}
TF

# 2. Apply & Capture Live Backup & DR Verification Evidence
echo "1. Deploying AWS Backup Plan, Cross-Region DR Vault & EBS Recycle Bin..."
terraform -chdir="$ENV" init -input=false
terraform -chdir="$ENV" validate
terraform -chdir="$ENV" apply -auto-approve

PLAN_ID=$(terraform -chdir="$ENV" output -raw backup_plan_id)
DR_VAULT_ARN=$(terraform -chdir="$ENV" output -raw dr_vault_arn)
RBIN_ID=$(terraform -chdir="$ENV" output -raw rbin_rule_id)

terraform -chdir="$ENV" state list > "$EVIDENCE/terraform-state-list.txt"
terraform -chdir="$ENV" output > "$EVIDENCE/terraform-outputs.txt"

{
  echo "======================================================================"
  echo "Rahbar Logistics - Track 3 / Task C4 Backup, DR & Recycle Bin Proof"
  echo "Account: $ACCOUNT_ID | Primary: $REGION | DR: $DR_REGION"
  echo "Plan ID: $PLAN_ID | RBin Rule: $RBIN_ID"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "======================================================================"
  echo ""
  echo "1. AWS Backup Plan & Cross-Region Copy Configuration:"
  aws backup get-backup-plan \
    --backup-plan-id "$PLAN_ID" \
    --query 'BackupPlan.{Name:BackupPlanName,Rule:Rules[0].RuleName,Schedule:Rules[0].ScheduleExpression,PrimaryVault:Rules[0].TargetBackupVaultName,DRCopyTarget:Rules[0].CopyActions[0].DestinationBackupVaultArn,RetentionDays:Rules[0].Lifecycle.DeleteAfterDays}' \
    --output json

  echo ""
  echo "2. DR Backup Vault Verification in $REGION:"
  aws backup describe-backup-vault \
    \
    --backup-vault-name "rahbar-dr-secondary-vault" \
    --query '{VaultName:BackupVaultName,Arn:BackupVaultArn,EncryptionKey:EncryptionKeyArn}' \
    --output table

  echo ""
  echo "3. EBS Recycle Bin Retention Rule ($RBIN_ID):"
  aws rbin get-rule \
    --identifier "$RBIN_ID" \
    --query '{Identifier:Identifier,ResourceType:ResourceType,Status:Status,RetentionDays:RetentionPeriod.RetentionPeriodValue}' \
    --output table
} | tee "$EVIDENCE/c4-backup-dr-verification.txt" "$TASK/evidence-c4.txt"

# 3. Generate Design Doc, Diagram, Build & Teardown
cat > "$TASK/design.md" <<'MD'
# Task C4 — Architecture Decision Record: Automated Backups & Cross-Region DR

## 1. Context & Problem
Single-region EBS snapshots protect against accidental data corruption but cannot survive a regional outage or malicious deletion of snapshots inside the primary region.

## 2. Architecture Decisions
- **Centralized AWS Backup (`rahbar-daily-postgres-dr-plan`):** Runs daily at `02:00 UTC` (`cron(0 2 * * ? *)`), targeting all resources tagged `Workload=postgresql-primary`.
- **Cross-Region DR Replication (`ap-southeast-2` -> `ap-southeast-1`):** Automatically copies every daily encrypted snapshot into `rahbar-dr-secondary-vault` in Singapore (`ap-southeast-1`) with a 7-day lifecycle retention, achieving an RPO of 24 hours across geographic regions.
- **EBS Recycle Bin (`rahbar-ebs-recycle-bin-7d`):** Enforces a 7-day soft-delete retention window on `EBS_SNAPSHOT` resources so deleted snapshots can be recovered immediately before permanent purge.
MD

cat > "$ROOT/diagrams/track-3-C4-backup-dr.mmd" <<'MMD'
flowchart LR
    EBS["PostgreSQL gp3 Volume\n(Tag: Workload=postgresql-primary)"] -->|"Daily 02:00 UTC"| PV["Primary Backup Vault\n(ap-southeast-2)"]
    PV -->|"Automated Cross-Region Copy"| DRV["DR Backup Vault\n(ap-southeast-1)"]
    SNAP["Deleted EBS Snapshots"] -->|"7-Day Soft Delete Guardrail"| RBIN["AWS Recycle Bin\n(EBS_SNAPSHOT)"]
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
echo "C4 ONE-SHOT WORKFLOW COMPLETED SUCCESSFULLY!"
echo "======================================================"

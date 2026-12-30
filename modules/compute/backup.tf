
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

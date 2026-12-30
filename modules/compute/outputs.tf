output "ebs_encryption_by_default" {
  value = aws_ebs_encryption_by_default.this.enabled
}

output "imds_v2_default_tokens" {
  value = aws_ec2_instance_metadata_defaults.this.http_tokens
}

output "golden_ami_id" {
  value = data.aws_ami.al2023_ami.id
}

output "launch_template_id" {
  value = aws_launch_template.app.id
}

output "launch_template_latest_version" {
  value = aws_launch_template.app.latest_version
}

output "postgres_volume_id" {
  value = aws_ebs_volume.postgres_data.id
}

output "backup_plan_id" {
  value = aws_backup_plan.daily_dr.id
}

output "dr_vault_arn" {
  value = aws_backup_vault.dr.arn
}

output "rbin_rule_id" {
  value = aws_rbin_rule.ebs_snapshots.id
}

output "asg_name" {
  value = aws_autoscaling_group.app.name
}

output "cpu_scaling_policy_arn" {
  value = aws_autoscaling_policy.cpu_target.arn
}

output "alb_dns_name" {
  value = aws_lb.app.dns_name
}

output "alb_arn" {
  value = aws_lb.app.arn
}

output "listener_arn" {
  value = aws_lb_listener.http.arn
}

output "canary_alarm_name" {
  value = aws_cloudwatch_metric_alarm.canary_5xx_spike.alarm_name
}

output "unhealthy_alarm_name" {
  value = aws_cloudwatch_metric_alarm.unhealthy_hosts.alarm_name
}

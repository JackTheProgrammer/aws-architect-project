output "ebs_encryption_by_default" {
  value = module.compute.ebs_encryption_by_default
}

output "imds_v2_default_tokens" {
  value = module.compute.imds_v2_default_tokens
}

output "golden_ami_id" {
  value = module.compute.golden_ami_id
}

output "launch_template_id" {
  value = module.compute.launch_template_id
}

output "launch_template_latest_version" {
  value = module.compute.launch_template_latest_version
}

output "postgres_volume_id" {
  value = module.compute.postgres_volume_id
}

output "backup_plan_id" {
  value = module.compute.backup_plan_id
}

output "dr_vault_arn" {
  value = module.compute.dr_vault_arn
}

output "rbin_rule_id" {
  value = module.compute.rbin_rule_id
}

output "asg_name" {
  value = module.compute.asg_name
}

output "cpu_scaling_policy_arn" {
  value = module.compute.cpu_scaling_policy_arn
}

output "alb_dns_name" {
  value = module.compute.alb_dns_name
}

output "alb_arn" {
  value = module.compute.alb_arn
}

output "listener_arn" {
  value = module.compute.listener_arn
}

output "canary_alarm_name" {
  value = module.compute.canary_alarm_name
}

output "unhealthy_alarm_name" {
  value = module.compute.unhealthy_alarm_name
}

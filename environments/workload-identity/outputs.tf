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

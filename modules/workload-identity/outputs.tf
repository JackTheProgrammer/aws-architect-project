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

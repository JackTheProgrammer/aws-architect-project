
# ---------------------------------------------------------
# IAM ROLE OUTPUTS
# ---------------------------------------------------------

output "role_names" {
  description = "Names of the IAM roles created by this module."
  value       = keys(aws_iam_role.this)
}

output "role_arns" {
  description = "ARNs of the IAM roles created by this module."
  value = {
    for role_name, role in aws_iam_role.this :
    role_name => role.arn
  }
}

# ---------------------------------------------------------
# IAM USER OUTPUTS
# ---------------------------------------------------------

output "user_names" {
  description = "Names of the IAM users managed by this module."
  value       = keys(aws_iam_user.this)
}

output "user_arns" {
  description = "ARNs of the IAM users managed by this module."
  value = {
    for username, user in aws_iam_user.this :
    username => user.arn
  }
}

# ---------------------------------------------------------
# CUSTOMER-MANAGED POLICY OUTPUTS
# ---------------------------------------------------------

output "custom_policy_arns" {
  description = "ARNs of the customer-managed IAM policies."
  value = {
    for policy_name, policy in aws_iam_policy.this :
    policy_name => policy.arn
  }
}

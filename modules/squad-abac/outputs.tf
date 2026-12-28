output "abac_policy_arn" {
  value = aws_iam_policy.squad_abac.arn
}

output "squad_role_arn" {
  value = aws_iam_role.squad_developer.arn
}

output "tagged_developers" {
  value = { for k, v in terraform_data.developer_squad : k => v.input.squad }
}

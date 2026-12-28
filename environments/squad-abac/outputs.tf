output "abac_policy_arn" {
  value = module.squad_abac.abac_policy_arn
}

output "squad_role_arn" {
  value = module.squad_abac.squad_role_arn
}

output "tagged_developers" {
  value = module.squad_abac.tagged_developers
}

output "fixed_policy_arns" {
  value = {
    inc1_passrole      = aws_iam_policy.inc1_passrole_fixed.arn
    inc2_s3_list       = aws_iam_policy.inc2_s3_list_fixed.arn
    inc3_region_global = aws_iam_policy.inc3_region_global_fixed.arn
    inc4_kms_decrypt   = aws_iam_policy.inc4_kms_decrypt_fixed.arn
  }
}

output "fixed_role_arns" {
  value = {
    inc5_lambda_trust = aws_iam_role.inc5_lambda_trust_fixed.arn
    inc6_external_id  = aws_iam_role.inc6_external_id_fixed.arn
  }
}

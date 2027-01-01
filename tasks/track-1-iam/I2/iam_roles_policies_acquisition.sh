#!/usr/bin/env bash
set -euo pipefail

{
  roles=$(aws iam list-roles --max-items 1000 --query 'Roles[].RoleName' --output text | tr '\t' '\n' | grep -i "^Rahbar-")

  for role in $roles; do
    echo "=========================================="
    echo "Role: $role"

    echo "--- Managed Policies ---"
    policy_arns=$(aws iam list-attached-role-policies \
      --role-name "$role" \
      --query 'AttachedPolicies[].PolicyArn' \
      --output text)

    for arn in $policy_arns; do
      echo "Policy ARN: $arn"
      version=$(aws iam get-policy --policy-arn "$arn" --query 'Policy.DefaultVersionId' --output text)
      aws iam get-policy-version --policy-arn "$arn" --version-id "$version" --query 'PolicyVersion.Document' --output json
    done

    echo "--- Inline Policies ---"
    inline_names=$(aws iam list-role-policies \
      --role-name "$role" \
      --query 'PolicyNames' \
      --output text)

    for pname in $inline_names; do
      echo "Inline Policy Name: $pname"
      aws iam get-role-policy --role-name "$role" --policy-name "$pname" --query 'PolicyDocument' --output json
    done
  done
} 2>&1 | tee evidence/track-1/I2/rahbar_iam_roles_policies.txt

#!/usr/bin/env bash
set -uo pipefail

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
REGION=$(aws configure get region || echo "ap-southeast-2")
ROLE_ARN="arn:aws:iam::${ACCOUNT_ID}:role/Rahbar-I5-Squad-Developer-Role"
INSTANCE_ARN="arn:aws:ec2:${REGION}:${ACCOUNT_ID}:instance/i-0abcdef1234567890"

OUT_FILE="evidence/track-1/I5/abac-matrix-results.txt"
mkdir -p "$(dirname "$OUT_FILE")"

TOTAL=0
PASSED=0
FAILED=0

run_abac_test() {
  local label="$1"
  local principal_squad="$2"
  local action="$3"
  local resource="$4"
  local extra_key="$5"
  local extra_val="$6"
  local expected="$7"

  local ctx
  if [[ -n "$extra_key" ]]; then
    ctx=$(jq -cn \
      --arg reg "$REGION" \
      --arg psquad "$principal_squad" \
      --arg ekey "$extra_key" \
      --arg eval "$extra_val" \
      '[
        {ContextKeyName: "aws:RequestedRegion", ContextKeyValues: [$reg], ContextKeyType: "string"},
        {ContextKeyName: "aws:PrincipalTag/Squad", ContextKeyValues: [$psquad], ContextKeyType: "string"},
        {ContextKeyName: $ekey, ContextKeyValues: [$eval], ContextKeyType: (if $ekey == "aws:TagKeys" then "stringList" else "string" end)}
      ]')
  else
    ctx=$(jq -cn \
      --arg reg "$REGION" \
      --arg psquad "$principal_squad" \
      '[
        {ContextKeyName: "aws:RequestedRegion", ContextKeyValues: [$reg], ContextKeyType: "string"},
        {ContextKeyName: "aws:PrincipalTag/Squad", ContextKeyValues: [$psquad], ContextKeyType: "string"}
      ]')
  fi

  local actual
  actual=$(aws iam simulate-principal-policy \
    --policy-source-arn "$ROLE_ARN" \
    --action-names "$action" \
    --resource-arns "$resource" \
    --context-entries "$ctx" \
    --query 'EvaluationResults[0].EvalDecision' \
    --output text 2>&1)

  TOTAL=$((TOTAL + 1))
  if [[ "$actual" == "$expected" ]]; then
    PASSED=$((PASSED + 1))
    printf "%-42s | %-10s | %-22s | %-14s | PASS\n" "$label" "$principal_squad" "$action" "$actual"
  else
    FAILED=$((FAILED + 1))
    printf "%-42s | %-10s | %-22s | %-14s | FAIL (expected %s)\n" "$label" "$principal_squad" "$action" "$actual" "$expected"
  fi
}

{
  echo "========================================================================================================="
  echo "Rahbar Logistics - Track 1 / Task I5 ABAC Squad Isolation Matrix"
  echo "Account: $ACCOUNT_ID | Region: $REGION | Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "========================================================================================================="
  printf "%-42s | %-10s | %-22s | %-14s | RESULT\n" "TEST SCENARIO" "PRINCIPAL" "ACTION" "DECISION"
  echo "---------------------------------------------------------------------------------------------------------"

  # 1. Tracking dev manages Tracking EC2 -> ALLOWED
  run_abac_test "Tracking dev stops Tracking EC2" "tracking" "ec2:StopInstances" "$INSTANCE_ARN" "aws:ResourceTag/Squad" "tracking" "allowed"
  run_abac_test "Tracking dev terminates Tracking EC2" "tracking" "ec2:TerminateInstances" "$INSTANCE_ARN" "aws:ResourceTag/Squad" "tracking" "allowed"

  # 2. Tracking dev tries to manage Pickups EC2 -> DENIED (implicitDeny)
  run_abac_test "Tracking dev stops Pickups EC2 (Blocked)" "tracking" "ec2:StopInstances" "$INSTANCE_ARN" "aws:ResourceTag/Squad" "pickups" "implicitDeny"
  run_abac_test "Tracking dev terminates Pickups EC2 (Blocked)" "tracking" "ec2:TerminateInstances" "$INSTANCE_ARN" "aws:ResourceTag/Squad" "pickups" "implicitDeny"

  # 3. Pickups dev manages Pickups EC2 -> ALLOWED
  run_abac_test "Pickups dev stops Pickups EC2" "pickups" "ec2:StopInstances" "$INSTANCE_ARN" "aws:ResourceTag/Squad" "pickups" "allowed"

  # 4. Pickups dev tries to manage Tracking EC2 -> DENIED (implicitDeny)
  run_abac_test "Pickups dev stops Tracking EC2 (Blocked)" "pickups" "ec2:StopInstances" "$INSTANCE_ARN" "aws:ResourceTag/Squad" "tracking" "implicitDeny"

  # 5. Anti-Escalation: Developer tries to modify Squad tag on IAM user or EC2 -> EXPLICIT DENY
  run_abac_test "Dev tries to re-tag own IAM Squad tag" "tracking" "iam:TagUser" "arn:aws:iam::${ACCOUNT_ID}:user/rahbar-dev-01" "aws:TagKeys" "Squad" "explicitDeny"
  run_abac_test "Dev tries to re-tag EC2 Squad tag" "tracking" "ec2:CreateTags" "$INSTANCE_ARN" "aws:TagKeys" "Squad" "explicitDeny"

  echo "========================================================================================================="
  echo "TOTAL TESTS: $TOTAL | PASSED: $PASSED | FAILED: $FAILED"
  echo "========================================================================================================="
  [[ "$FAILED" -eq 0 ]]
} | tee "$OUT_FILE" "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/evidence-abac-matrix.txt"

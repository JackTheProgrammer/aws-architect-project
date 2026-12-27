#!/usr/bin/env bash
set -uo pipefail

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
REGION="ap-southeast-2"

OUT_FILE="evidence/track-1/I2-persona-matrix-results.txt"
TASK_OUT="tasks/track-1-iam/I2/evidence-matrix.txt"

mkdir -p "$(dirname "$OUT_FILE")" "$(dirname "$TASK_OUT")"

ROLES=(
  "Rahbar-CTO-Role"
  "Rahbar-Developer-Role"
  "Rahbar-Contractor-Role"
  "Rahbar-Finance-Role"
  "Rahbar-Auditor-Role"
)

ACTIONS=(
  "iam:CreateUser"
  "ec2:DescribeInstances"
  "ec2:DescribeSecurityGroups"
  "ec2:StartInstances"
  "ec2:StopInstances"
  "ec2:RebootInstances"
  "ec2:TerminateInstances"
  "ec2:ModifyInstanceAttribute"
  "s3:ListAllMyBuckets"
  "s3:GetBucketLocation"
  "s3:GetBucketPolicy"
  "s3:GetBucketEncryption"
  "s3:GetBucketVersioning"
  "s3:GetLifecycleConfiguration"
  "s3:GetPublicAccessBlock"
  "s3:GetObject"
  "ce:GetCostAndUsage"
  "budgets:DescribeBudgets"
  "budgets:ViewBudget"
  "ce:GetCostForecast"
)

EC2_ARN="arn:aws:ec2:${REGION}:${ACCOUNT_ID}:instance/i-0123456789abcdef0"
BUCKET_ARN="arn:aws:s3:::rahbar-i2-simulation-bucket"
OBJECT_ARN="${BUCKET_ARN}/test-object"

TOTAL=0
PASSED=0
FAILED=0

get_resource() {
  case "$1" in
    ec2:StartInstances|ec2:StopInstances|ec2:RebootInstances|ec2:TerminateInstances|ec2:ModifyInstanceAttribute)
      echo "$EC2_ARN" ;;
    s3:GetBucketLocation|s3:GetBucketPolicy|s3:GetBucketEncryption|s3:GetBucketVersioning|s3:GetLifecycleConfiguration|s3:GetPublicAccessBlock)
      echo "$BUCKET_ARN" ;;
    s3:GetObject)
      echo "$OBJECT_ARN" ;;
    *)
      echo "*" ;;
  esac
}

get_expected() {
  local role="$1"
  local action="$2"
  local env="$3"

  case "$role" in
    Rahbar-CTO-Role)
      echo "allowed" ;;

    Rahbar-Developer-Role|Rahbar-Contractor-Role)
      case "$action" in
        ec2:DescribeInstances|ec2:DescribeSecurityGroups)
          echo "allowed" ;;
        ec2:StartInstances|ec2:StopInstances|ec2:RebootInstances|ec2:TerminateInstances|ec2:ModifyInstanceAttribute)
          if [[ "$env" == "prod" ]]; then
            echo "explicitDeny"
          else
            echo "allowed"
          fi ;;
        *)
          echo "implicitDeny" ;;
      esac ;;

    Rahbar-Finance-Role)
      case "$action" in
        ce:GetCostAndUsage|budgets:DescribeBudgets|budgets:ViewBudget|ce:GetCostForecast)
          echo "allowed" ;;
        *)
          echo "implicitDeny" ;;
      esac ;;

    Rahbar-Auditor-Role)
      case "$action" in
        ec2:DescribeInstances|ec2:DescribeSecurityGroups|s3:ListAllMyBuckets|s3:GetBucketLocation|s3:GetBucketPolicy|s3:GetBucketEncryption|s3:GetBucketVersioning|s3:GetLifecycleConfiguration|s3:GetPublicAccessBlock)
          echo "allowed" ;;
        *)
          echo "implicitDeny" ;;
      esac ;;
  esac
}

run_test() {
  local role="$1"
  local action="$2"
  local env="$3"
  local expected="$4"
  local resource="$5"
  local role_arn="arn:aws:iam::${ACCOUNT_ID}:role/${role}"

  local args=(
    iam simulate-principal-policy
    --policy-source-arn "$role_arn"
    --action-names "$action"
    --resource-arns "$resource"
    --context-entries
    "ContextKeyName=aws:RequestedRegion,ContextKeyValues=${REGION},ContextKeyType=string"
  )

  if [[ "$env" != "none" ]]; then
    args+=(
      "ContextKeyName=ec2:ResourceTag/Env,ContextKeyValues=${env},ContextKeyType=string"
    )
  fi

  local actual
  if actual=$(aws "${args[@]}" \
      --query 'EvaluationResults[0].EvalDecision' \
      --output text 2>&1); then
    :
  else
    actual="ERROR: ${actual//$'\n'/ }"
  fi

  TOTAL=$((TOTAL + 1))

  if [[ "$actual" == "$expected" ]]; then
    PASSED=$((PASSED + 1))
    printf '%-26s %-32s %-9s %-15s %-8s\n' \
      "$role" "$action" "$env" "$actual" "PASS"
  else
    FAILED=$((FAILED + 1))
    printf '%-26s %-32s %-9s %-15s %-8s\n' \
      "$role" "$action" "$env" "$actual" "FAIL"
    printf '  Expected: %s | Resource: %s\n' "$expected" "$resource"
  fi
}

{
  echo "Rahbar Logistics - Track 1 / I2 Permission Matrix"
  echo "Account: ${ACCOUNT_ID} | Region: ${REGION}"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo ""
  printf '%-26s %-32s %-9s %-15s %-8s\n' \
    "ROLE" "ACTION" "ENV" "DECISION" "RESULT"
  echo "------------------------------------------------------------------------------------------------"

  for ROLE in "${ROLES[@]}"; do
    echo ""
    echo ">>> ${ROLE}"

    for ACTION in "${ACTIONS[@]}"; do
      RESOURCE=$(get_resource "$ACTION")

      case "$ACTION" in
        ec2:StartInstances|ec2:StopInstances|ec2:RebootInstances|ec2:TerminateInstances|ec2:ModifyInstanceAttribute)
          if [[ "$ROLE" == "Rahbar-Developer-Role" || "$ROLE" == "Rahbar-Contractor-Role" ]]; then
            for ENV in dev staging prod; do
              EXPECTED=$(get_expected "$ROLE" "$ACTION" "$ENV")
              run_test "$ROLE" "$ACTION" "$ENV" "$EXPECTED" "$RESOURCE"
            done
          else
            EXPECTED=$(get_expected "$ROLE" "$ACTION" none)
            run_test "$ROLE" "$ACTION" none "$EXPECTED" "$RESOURCE"
          fi
          ;;
        *)
          EXPECTED=$(get_expected "$ROLE" "$ACTION" none)
          run_test "$ROLE" "$ACTION" none "$EXPECTED" "$RESOURCE"
          ;;
      esac
    done
  done

  echo ""
  echo "============================================================"
  echo "TOTAL TESTS : $TOTAL"
  echo "PASSED      : $PASSED"
  echo "FAILED      : $FAILED"
  echo "============================================================"

  [[ "$FAILED" -eq 0 ]]
} | tee "$OUT_FILE" "$TASK_OUT"

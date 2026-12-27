#!/usr/bin/env bash
set -uo pipefail

ROOT="$(pwd)"
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
REGION="ap-southeast-2"

TASK_DIR="tasks/track-1-iam/I2"
DOC_DIR="docs"
EVIDENCE_DIR="evidence/track-1/I2"

mkdir -p "$DOC_DIR" "$EVIDENCE_DIR"

# Preserve existing documentation before replacing it.
for FILE in \
  "$TASK_DIR/design-questions.md" \
  "$DOC_DIR/track-1-I2-design-decisions.md"; do
  if [[ -f "$FILE" ]]; then
    cp "$FILE" "${FILE}.backup-$(date -u +%Y%m%d%H%M%S)"
  fi
done

###############################################################################
# 1. Generate the comprehensive role permission matrix
###############################################################################

cat > "$TASK_DIR/test-matrix.sh" <<'MATRIX'
#!/usr/bin/env bash
set -uo pipefail

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
REGION="ap-southeast-2"

OUT_FILE="evidence/track-1/I2/I2-persona-matrix-results.txt"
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
MATRIX

chmod +x "$TASK_DIR/test-matrix.sh"

###############################################################################
# 2. Generate I2 design questions
###############################################################################

cat > "$TASK_DIR/design-questions.md" <<'DESIGN'
# I2 - An Access Model for the People

## 1. How are identities organised, and why does this structure work at 100 staff?

The lab uses individual IAM identities for the nine Rahbar users, with permissions
provided through five IAM roles:

| Persona | IAM role | Users |
|---|---|---|
| CTO | Rahbar-CTO-Role | rahbar-cto-01 |
| Developer | Rahbar-Developer-Role | rahbar-dev-01 to rahbar-dev-04 |
| Contractor | Rahbar-Contractor-Role | rahbar-contractor-01 |
| Finance | Rahbar-Finance-Role | rahbar-finance-01 |
| Auditor | Rahbar-Auditor-Role | rahbar-auditor-01 and rahbar-auditor-02 |

No permissions are attached directly to the Rahbar IAM users. The users assume
their assigned roles, and the role policies determine their permissions.

IAM group creation and group-policy attachment were denied in this lab account.
Therefore, role-based access was used as the working implementation.

For an organisation of 100 staff, individual user-to-role trust relationships
would not be the preferred long-term approach. Rahbar should use centrally
managed workforce identities and group-based role assignments through IAM
Identity Center. Staff changes would then be managed through directory groups
and permission sets rather than individual IAM policy changes.

## 2. What should Rahbar use for sign-in across several accounts and a company directory?

The target architecture is AWS IAM Identity Center integrated with the company's
central identity provider.

The company directory should manage employee identities and group membership.
IAM Identity Center should map those groups to permission sets and AWS accounts.
MFA should be enforced through the organisation's identity provider or the
central workforce authentication policy.

This provides central provisioning, single sign-on, consistent permissions,
and simpler employee onboarding and offboarding.

This integration was not deployed in the current lab. The lab operates from a
constrained member/builder account and does not have the required management
account or delegated Identity Center administration access to build and manage
the organisation-wide workforce integration.

This is an account and organisation administration limitation in this lab,
not a claim that every AWS Free Tier account is universally prohibited from
using IAM Identity Center.

## 3. How is auditor access restricted to configuration rather than customer data?

The auditor role has the AWS managed SecurityAudit policy and a custom S3
configuration-read policy.

The custom policy permits bucket listing and selected bucket configuration
operations, such as reading bucket policies, encryption, versioning, lifecycle
configuration, and public-access-block settings.

The custom policy does not grant s3:GetObject. The permission simulator tests
bucket listing, configuration reads, and object retrieval separately.

## 4. How is finance access restricted?

The finance role has a dedicated billing and cost policy. It permits the
specified billing, Cost Explorer, and Budgets read operations.

It does not grant EC2 instance-listing or management permissions. The permission
matrix tests billing and budget actions against EC2 actions.

## 5. How are developer production restrictions implemented?

The developer role can inspect EC2 configuration and manage instances tagged
Env=dev or Env=staging.

The policy explicitly denies the selected EC2 modification actions when the
instance is tagged Env=prod. The matrix tests the same actions against dev,
staging, and prod resource-tag contexts.

## 6. MFA implementation status

MFA enforcement was deliberately omitted from this lab implementation.

The original requirement is that console and CLI access must require MFA, and
that a user with only long-term access keys and no MFA-authenticated session
must be denied. This acceptance criterion is NOT MET.

Nine separate user-device enrollment and activation workflows would require
individual authenticator setup and TOTP-based activation. Terraform can
provision virtual MFA device resources, but it cannot independently enroll
each person's authenticator or produce the user's activation codes.

This is recorded as a lab implementation and time constraint. AWS Free Tier
does not universally disable MFA; MFA remains a required production control
and must be implemented before this design is used for real workforce access.

## 7. Testing scope and limitations

The permission matrix uses IAM policy simulation against each persona role.
It tests role policy decisions, including resource-tag conditions. It does not
represent a live console login or a real assumed-role session for every user.

The role trust policies and user-to-role assignments must also be reviewed.
The simulator results must not be presented as proof that actual user login,
MFA enforcement, or Identity Center federation has been completed.
DESIGN

###############################################################################
# 3. Generate the design and implementation record
###############################################################################

cat > "$DOC_DIR/track-1-I2-design-decisions.md" <<'DOC'
# Track 1 - I2: Identity and Access Management Design

## Objective

Implement a role-based access model for Rahbar Logistics that separates
administrative, development, contractor, finance, and auditor permissions.

## Implemented identity structure

Nine Rahbar IAM users were created and mapped to five IAM roles:

- Rahbar-CTO-Role
- Rahbar-Developer-Role
- Rahbar-Contractor-Role
- Rahbar-Finance-Role
- Rahbar-Auditor-Role

Permissions are attached to roles rather than directly to Rahbar users.

## Role permission design

| Role | Permissions |
|---|---|
| CTO | AdministratorAccess and Billing |
| Developer | Custom EC2 permissions for dev/staging, with explicit production deny |
| Contractor | Custom EC2 permissions for dev/staging, with explicit production deny |
| Finance | Billing, Cost Explorer, and Budgets read permissions |
| Auditor | SecurityAudit and custom S3 configuration-read permissions |

## Implementation adaptation

IAM group operations were denied by the lab account's organisation-level
restrictions. The implementation therefore uses IAM roles and role trust
relationships instead of IAM groups.

The role-based implementation is suitable for demonstrating permission
separation in this lab. For a workforce of 100 staff, the target design is
IAM Identity Center integrated with the corporate identity provider and
centrally managed groups and permission sets.

## MFA deviation

MFA enforcement was not implemented. The requirement that console and CLI
access must require MFA, including denial of long-term access-key-only
sessions, remains unmet.

Nine individual authenticator enrollment and activation workflows were not
completed in this lab. Terraform can provision virtual MFA device resources,
but cannot independently perform each user's authenticator enrollment and
TOTP activation.

This is a deliberate lab scope deviation. It is not a universal restriction
of AWS Free Tier. MFA must be enabled before production use.

## Identity Center deviation

IAM Identity Center integration with the corporate directory was documented
as the target architecture but not deployed. The current lab account does not
have the management-account or delegated administration access needed to
configure the organisation-wide workforce integration.

## Testing

The accompanying test-matrix.sh script uses IAM policy simulation to test
the five persona roles against 20 actions. It also tests five EC2 modification
actions against dev, staging, and prod resource-tag contexts for the
Developer and Contractor roles.

The simulator evaluates role policies. It does not prove live user sign-in,
role assumption, MFA enforcement, or federation.

## Evidence

Generated evidence is stored in:

- evidence/track-1/I2-persona-matrix-results.txt
- evidence/track-1/I2/
- tasks/track-1-iam/I2/evidence-matrix.txt

## Final status

The role-based IAM deployment is implemented. Permission matrix and
structural checks are generated by the completion script.

MFA enforcement and the long-term-key-without-MFA denial acceptance test
remain explicitly outstanding.
DOC

###############################################################################
# 4. Verify actual users, roles, policies, and attachments
###############################################################################

VERIFY_FILE="$EVIDENCE_DIR/structural-verification.txt"

{
  echo "Rahbar Logistics - I2 Structural Verification"
  echo "Account: $ACCOUNT_ID"
  echo "Region: $REGION"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo ""

  echo "=== Rahbar IAM users ==="
  aws iam list-users \
    --query 'Users[?starts_with(UserName, `rahbar-`)].UserName' \
    --output table

  echo ""
  echo "=== Rahbar IAM roles ==="
  aws iam list-roles \
    --query 'Roles[?starts_with(RoleName, `Rahbar-`)].RoleName' \
    --output table

  echo ""
  echo "=== Direct user policy verification ==="

  USERS=(
    rahbar-cto-01
    rahbar-dev-01
    rahbar-dev-02
    rahbar-dev-03
    rahbar-dev-04
    rahbar-contractor-01
    rahbar-finance-01
    rahbar-auditor-01
    rahbar-auditor-02
  )

  for USER in "${USERS[@]}"; do
    ATTACHED=$(aws iam list-attached-user-policies \
      --user-name "$USER" \
      --query 'length(AttachedPolicies)' --output text)

    INLINE=$(aws iam list-user-policies \
      --user-name "$USER" \
      --query 'length(PolicyNames)' --output text)

    printf '%-28s managed=%s inline=%s\n' "$USER" "$ATTACHED" "$INLINE"
  done

  echo ""
  echo "=== Role policy attachments ==="

  ROLES=(
    Rahbar-CTO-Role
    Rahbar-Developer-Role
    Rahbar-Contractor-Role
    Rahbar-Finance-Role
    Rahbar-Auditor-Role
  )

  for ROLE in "${ROLES[@]}"; do
    echo ""
    echo "--- $ROLE ---"
    aws iam list-attached-role-policies \
      --role-name "$ROLE" \
      --output table

    echo "Trust policy:"
    aws iam get-role \
      --role-name "$ROLE" \
      --query 'Role.AssumeRolePolicyDocument' \
      --output json
  done

} 2>&1 | tee "$VERIFY_FILE"

###############################################################################
# 5. Run the permission matrix
###############################################################################

echo ""
echo "============================================================"
echo " Running I2 permission matrix"
echo "============================================================"

if bash "$TASK_DIR/test-matrix.sh"; then
  MATRIX_STATUS="PASS"
else
  MATRIX_STATUS="FAIL - review matrix evidence"
fi

###############################################################################
# 6. Generate final completion report
###############################################################################

REPORT="$EVIDENCE_DIR/I2-completion-report.txt"

{
  echo "Rahbar Logistics - I2 Completion Report"
  echo "Account: $ACCOUNT_ID"
  echo "Region: $REGION"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo ""
  echo "Permission matrix execution: $MATRIX_STATUS"
  echo ""
  echo "Structural evidence:"
  echo "$VERIFY_FILE"
  echo ""
  echo "Permission matrix:"
  echo "evidence/track-1/I2-persona-matrix-results.txt"
  echo ""
  echo "Design questions:"
  echo "$TASK_DIR/design-questions.md"
  echo ""
  echo "Design decisions:"
  echo "$DOC_DIR/track-1-I2-design-decisions.md"
  echo ""
  echo "MFA STATUS: NOT IMPLEMENTED"
  echo "Long-term-key-only without MFA denial: NOT TESTED / NOT MET"
  echo "IAM Identity Center workforce federation: DESIGN DOCUMENTED, NOT DEPLOYED"
  echo ""
  echo "No Terraform apply was performed by this script."
} | tee "$REPORT"

echo ""
echo "============================================================"
echo " I2 ONE-SHOT COMPLETION WORKFLOW FINISHED"
echo " Permission matrix status: $MATRIX_STATUS"
echo " Report: $REPORT"
echo "============================================================"

if [[ "$MATRIX_STATUS" != "PASS" ]]; then
  exit 1
fi


#!/usr/bin/env bash

set -uo pipefail

# ============================================================
# I3 - Workload IAM Policy Access Matrix
# Tests S3 read, write, prefix listing and bucket enumeration.
# ============================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
EVIDENCE="$ROOT/evidence/track-1/I3"

mkdir -p "$EVIDENCE"

cd "$ROOT" || exit 1

# Check required tools
for tool in terraform aws jq; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "ERROR: Required command not found: $tool"
        exit 1
    fi
done

# ------------------------------------------------------------
# 1. Read Terraform outputs
# ------------------------------------------------------------

echo "Reading Terraform outputs..."

BUCKET="$(terraform -chdir="$ROOT/environments/workload-identity" \
    output -raw bucket_name)" || exit 1

ROLE_ARNS="$(terraform -chdir="$ROOT/environments/workload-identity" \
    output -json workload_roles)" || exit 1

if [[ -z "$BUCKET" || -z "$ROLE_ARNS" ]]; then
    echo "ERROR: Missing Terraform outputs."
    exit 1
fi

echo "Bucket: $BUCKET"
echo

# ------------------------------------------------------------
# 2. Simulation function
# ------------------------------------------------------------

simulate() {
    local role_arn="$1"
    local action="$2"
    local resource="$3"
    local prefix="${4:-}"

    local cmd_output
    local context
    local decision

    if [[ -n "$prefix" ]]; then
        context="$(jq -cn --arg prefix "$prefix" \
            '[
                {
                    ContextKeyName: "aws:RequestedRegion",
                    ContextKeyValues: ["ap-southeast-2"],
                    ContextKeyType: "string"
                },
                {
                    ContextKeyName: "s3:prefix",
                    ContextKeyValues: [$prefix],
                    ContextKeyType: "string"
                }
            ]')"
    else
        context="$(jq -cn \
            '[{
                ContextKeyName: "aws:RequestedRegion",
                ContextKeyValues: ["ap-southeast-2"],
                ContextKeyType: "string"
            }]')"
    fi

    cmd_output="$(aws iam simulate-principal-policy \
        --policy-source-arn "$role_arn" \
        --action-names "$action" \
        --resource-arns "$resource" \
        --context-entries "$context" \
        --output json 2>&1)"

    if [[ $? -ne 0 ]]; then
        echo "ERROR: Simulation failed: $cmd_output" >&2
        return 1
    fi

    decision="$(jq -r \
        '.EvaluationResults[0].EvalDecision // "unknown"' \
        <<< "$cmd_output")"

    echo "$decision"
}

# ------------------------------------------------------------
# 3. Workload role definitions
# ------------------------------------------------------------

declare -A ROLE_NAMES=(
    ["notes-api"]="Rahbar-I3-notes-api-Role"
    ["tasks-api"]="Rahbar-I3-tasks-api-Role"
    ["nightly-reconciliation"]="Rahbar-I3-nightly-reconciliation-Role"
)

# ------------------------------------------------------------
# 4. Prepare CSV report
# ------------------------------------------------------------

REPORT="$EVIDENCE/policy-access-matrix.csv"

echo "workload,test,prefix,decision,result" > "$REPORT"

TOTAL=0
FAILURES=0

# ------------------------------------------------------------
# 5. Run permission matrix
# ------------------------------------------------------------

for WORKLOAD in notes-api tasks-api nightly-reconciliation; do

    ROLE_ARN="$(jq -r --arg name "$WORKLOAD" \
        '.[$name] // empty' <<< "$ROLE_ARNS")"

    if [[ -z "$ROLE_ARN" || "$ROLE_ARN" == "null" ]]; then
        echo "ERROR: Role ARN not found for $WORKLOAD"
        exit 1
    fi

    echo "============================================================"
    echo "WORKLOAD: $WORKLOAD"
    echo "ROLE: $ROLE_ARN"
    echo "============================================================"

    for PREFIX in photos pod reports; do

        OBJECT_ARN="arn:aws:s3:::$BUCKET/$PREFIX/i3-acceptance-test.txt"
        BUCKET_ARN="arn:aws:s3:::$BUCKET"
        PREFIX_VALUE="$PREFIX/"

        # Determine expected permissions
        READ_ALLOW=false
        WRITE_ALLOW=false
        LIST_ALLOW=false

        case "$WORKLOAD:$PREFIX" in
            notes-api:photos)
                READ_ALLOW=true
                WRITE_ALLOW=true
                LIST_ALLOW=true
                ;;
            tasks-api:pod)
                READ_ALLOW=true
                WRITE_ALLOW=true
                LIST_ALLOW=true
                ;;
            nightly-reconciliation:photos|nightly-reconciliation:pod)
                READ_ALLOW=true
                LIST_ALLOW=true
                ;;
            nightly-reconciliation:reports)
                WRITE_ALLOW=true
                LIST_ALLOW=true
                ;;
        esac

        # Define tests
        for TEST in READ WRITE LIST_PREFIX; do

            case "$TEST" in
                READ)
                    ACTION="s3:GetObject"
                    RESOURCE="$OBJECT_ARN"
                    EXPECTED="$READ_ALLOW"
                    CONTEXT=""
                    ;;
                WRITE)
                    ACTION="s3:PutObject"
                    RESOURCE="$OBJECT_ARN"
                    EXPECTED="$WRITE_ALLOW"
                    CONTEXT=""
                    ;;
                LIST_PREFIX)
                    ACTION="s3:ListBucket"
                    RESOURCE="$BUCKET_ARN"
                    EXPECTED="$LIST_ALLOW"
                    CONTEXT="$PREFIX_VALUE"
                    ;;
            esac

            DECISION="$(simulate "$ROLE_ARN" "$ACTION" \
                "$RESOURCE" "$CONTEXT")"

            if [[ $? -ne 0 ]]; then
                echo "ERROR: Could not test $WORKLOAD $TEST $PREFIX"
                exit 1
            fi

            if [[ "$EXPECTED" == true ]]; then
                if [[ "$DECISION" == "allowed" ]]; then
                    RESULT="PASS"
                else
                    RESULT="FAIL"
                fi
            else
                if [[ "$DECISION" != "allowed" ]]; then
                    RESULT="PASS"
                else
                    RESULT="FAIL"
                fi
            fi

            echo "$WORKLOAD,$TEST,$PREFIX,$DECISION,$RESULT" >> "$REPORT"

            printf "%-24s | %-12s | %-10s | %-15s | %s\n" \
                "$WORKLOAD" "$TEST" "$PREFIX" "$DECISION" "$RESULT"

            ((TOTAL+=1))

            if [[ "$RESULT" == "FAIL" ]]; then
                ((FAILURES+=1))
            fi

        done
    done

    # --------------------------------------------------------
    # Bucket enumeration must be denied
    # --------------------------------------------------------

    DECISION="$(simulate "$ROLE_ARN" \
        "s3:ListAllMyBuckets" "*")"

    if [[ $? -ne 0 ]]; then
        echo "ERROR: Could not test bucket enumeration for $WORKLOAD"
        exit 1
    fi

    if [[ "$DECISION" != "allowed" ]]; then
        RESULT="PASS"
    else
        RESULT="FAIL"
    fi

    echo "$WORKLOAD,LIST_ALL_BUCKETS,*,$DECISION,$RESULT" >> "$REPORT"

    printf "%-24s | %-12s | %-10s | %-15s | %s\n" \
        "$WORKLOAD" "LIST_ALL_BUCKETS" "*" "$DECISION" "$RESULT"

    ((TOTAL+=1))

    if [[ "$RESULT" == "FAIL" ]]; then
        ((FAILURES+=1))
    fi

    echo
done

# ------------------------------------------------------------
# 6. Final summary
# ------------------------------------------------------------

echo "============================================================"
echo "I3 POLICY ACCESS MATRIX SUMMARY"
echo "============================================================"

echo "Total tests : $TOTAL"
echo "Failures    : $FAILURES"
echo "Passed      : $((TOTAL - FAILURES))"
echo "Evidence    : $REPORT"

echo "============================================================"

if [[ "$FAILURES" -gt 0 ]]; then
    echo "RESULT: FAILED"
    exit 1
else
    echo "RESULT: ALL TESTS PASSED"
    exit 0
fi


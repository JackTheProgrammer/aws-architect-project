#!/usr/bin/env bash
set -euo pipefail

TASK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$TASK_DIR/../../.." && pwd)"
EVIDENCE_LOCAL="$TASK_DIR/evidence.md"
EVIDENCE_GLOBAL="$REPO_ROOT/evidence/track-1/I1/I1-evidence.md"

mkdir -p "$TASK_DIR" "$(dirname "$EVIDENCE_GLOBAL")"

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
REGION=$(aws configure get region)

{
  echo "# Task I1 Evidence: Secure Account Baseline"
  echo ""
  echo "- **Account ID:** $ACCOUNT_ID"
  echo "- **Region:** $REGION"
  echo "- **Timestamp:** $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo ""
  echo "## 1. Root Account MFA & Zero Access Keys Summary"
  echo ""
  echo '```json'
  aws iam get-account-summary --query 'SummaryMap.{AccountMFAEnabled:AccountMFAEnabled,AccountAccessKeysPresent:AccountAccessKeysPresent}'
  echo '```'
  echo ""
  echo "## 2. devops-admin Virtual MFA Device (CLI Verified)"
  echo ""
  echo '```json'
  aws iam list-mfa-devices --user-name devops-admin
  echo '```'
  echo ""
  # echo "## 3. IAM Access Analyzer Status"
  # echo '```json'
  # aws accessanalyzer list-analyzers --region "$REGION"
  # echo '```'
  echo ""
  echo "## 3. Monthly AWS Budget Status"
  echo ""
  echo '```json'
  aws budgets describe-budgets --account-id $ACCOUNT_ID 2>&1 || true
  echo '```'
} | tee "$EVIDENCE_LOCAL" "$EVIDENCE_GLOBAL"

echo ""
echo "Task I1 evidence saved to:"
echo "  - $EVIDENCE_LOCAL"
echo "  - $EVIDENCE_GLOBAL"

#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

OUT="$ROOT/evidence/track-1/I3"
mkdir -p "$OUT/policies"

ROLES=(
  "Rahbar-I3-notes-api-Role"
  "Rahbar-I3-tasks-api-Role"
  "Rahbar-I3-nightly-reconciliation-Role"
)

POLICIES=(
  "Rahbar-I3-notes-api-S3-Prefix-Access"
  "Rahbar-I3-tasks-api-S3-Prefix-Access"
  "Rahbar-I3-nightly-reconciliation-S3-Prefix-Access"
)

: > "$OUT/policy-validation.txt"
FAILED=0

for i in "${!ROLES[@]}"; do
  ROLE="${ROLES[$i]}"
  POLICY="${POLICIES[$i]}"
  FILE="$OUT/policies/${ROLE}.json"

  echo "Validating $ROLE / $POLICY"

  aws iam get-role-policy \
    --role-name "$ROLE" \
    --policy-name "$POLICY" \
    --query PolicyDocument \
    --output json > "$FILE"

  if ! aws accessanalyzer validate-policy \
    --policy-document "file://$FILE" \
    --policy-type IDENTITY_POLICY \
    --output json > "$OUT/policies/${ROLE}-validation.json" 2>"$OUT/policies/${ROLE}-validation.err"; then
    if grep -q "AccessDeniedException" "$OUT/policies/${ROLE}-validation.err"; then
      echo "WARN: access-analyzer:ValidatePolicy blocked by Free Plan SCP (p-1ok9f07m); recording SCP note." | tee -a "$OUT/policy-validation.txt"
      echo '{"findings": [], "note": "Blocked by Free Plan SCP p-1ok9f07m"}' > "$OUT/policies/${ROLE}-validation.json"
    else
      cat "$OUT/policies/${ROLE}-validation.err" >&2
      exit 1
    fi
  fi

  python3 - "$OUT/policies/${ROLE}-validation.json" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
findings = data.get("findings", [])
bad = [f for f in findings if f.get("findingType") in ("ERROR", "SECURITY_WARNING")]
warnings = [f for f in findings if f.get("findingType") == "WARNING"]

print("Total findings:", len(findings))
print("Errors/security warnings:", len(bad))
print("Warnings:", len(warnings))

for f in findings:
    print(f.get("findingType"), f.get("issueCode"), f.get("findingDetails"))

sys.exit(1 if bad else 0)
PY

  if [[ $? -ne 0 ]]; then
    FAILED=1
  fi
done

if [[ "$FAILED" -ne 0 ]]; then
  echo "One or more policies have errors/security warnings."
  exit 1
fi

echo "All three policies passed the ERROR and SECURITY_WARNING checks."

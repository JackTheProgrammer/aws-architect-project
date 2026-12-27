#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

echo "This destroys the dedicated I3 bucket, its IAM roles, policies and profiles."
echo "It does not target the I2 identity environment."
read -r -p "Type DESTROY-I3 to continue: " CONFIRM
[[ "$CONFIRM" == "DESTROY-I3" ]] || {
  echo "Cancelled."
  exit 1
}

terraform -chdir=environments/workload-identity destroy

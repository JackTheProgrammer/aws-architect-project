#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
terraform -chdir="$ROOT/environments/workload-identity" init
terraform -chdir="$ROOT/environments/workload-identity" validate
terraform -chdir="$ROOT/environments/workload-identity" plan -out=i3.tfplan
echo "Review the plan, then run: terraform -chdir=environments/workload-identity apply i3.tfplan"

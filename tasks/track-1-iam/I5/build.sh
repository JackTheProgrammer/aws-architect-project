#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
terraform -chdir="$ROOT/environments/squad-abac" init
terraform -chdir="$ROOT/environments/squad-abac" validate
terraform -chdir="$ROOT/environments/squad-abac" apply -auto-approve
bash "$ROOT/tasks/track-1-iam/I5/test-abac-matrix.sh"

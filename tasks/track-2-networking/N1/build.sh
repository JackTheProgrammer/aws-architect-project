#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
terraform -chdir="$ROOT/environments/networking" init
terraform -chdir="$ROOT/environments/networking" validate
terraform -chdir="$ROOT/environments/networking" apply -auto-approve

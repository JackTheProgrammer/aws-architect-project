#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
terraform -chdir="$ROOT/environments/access-review" destroy -auto-approve
aws iam untag-user --user-name rahbar-contractor-01 --tag-keys Status OffboardedDate || true

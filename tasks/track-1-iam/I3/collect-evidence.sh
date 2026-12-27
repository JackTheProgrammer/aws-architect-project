#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"
OUT="evidence/track-1/I3"
mkdir -p "$OUT"

terraform -chdir=environments/workload-identity state list \
  > "$OUT/terraform-state-list.txt"

terraform -chdir=environments/workload-identity output \
  > "$OUT/terraform-outputs.txt"

aws iam list-roles \
  --query 'Roles[?starts_with(RoleName, `Rahbar-I3-`)].[RoleName,Arn]' \
  --output table > "$OUT/iam-roles.txt"

aws iam list-instance-profiles \
  --query 'InstanceProfiles[?starts_with(InstanceProfileName, `Rahbar-I3-`)].[InstanceProfileName,Roles[0].RoleName]' \
  --output table > "$OUT/instance-profiles.txt"

aws s3api get-public-access-block \
  --bucket "$(terraform -chdir=environments/workload-identity output -raw bucket_name)" \
  > "$OUT/bucket-public-access-block.json"

aws s3api get-bucket-encryption \
  --bucket "$(terraform -chdir=environments/workload-identity output -raw bucket_name)" \
  > "$OUT/bucket-encryption.json"

aws s3api get-bucket-versioning \
  --bucket "$(terraform -chdir=environments/workload-identity output -raw bucket_name)" \
  > "$OUT/bucket-versioning.json"

echo "Evidence collection completed."

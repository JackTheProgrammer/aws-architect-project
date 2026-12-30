#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

REGION=$(aws configure get region || echo "ap-southeast-2")
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"

MODULE="$ROOT/modules/compute"
ENV="$ROOT/environments/compute"
TASK="$ROOT/tasks/track-3-compute/C3"
EVIDENCE="$ROOT/evidence/track-3/C3"

exec > >(tee "$EVIDENCE/workflow.log") 2>&1

echo "======================================================"
echo "RAHBAR C3 — POSTGRESQL STORAGE & GP3 EBS VOLUME TUNING"
echo "======================================================"
echo "Account: $ACCOUNT_ID | Region: $REGION"
echo

# 1. EXTEND MODULE: modules/compute (Dedicated High-IOPS gp3 EBS Volume for PostgreSQL)
cat > "$MODULE/storage.tf" <<'TF'
data "aws_availability_zones" "available" {
  state = "available"
}

# Dedicated PostgreSQL Data Volume (gp3 decouples IOPS & throughput from capacity)
resource "aws_ebs_volume" "postgres_data" {
  availability_zone = data.aws_availability_zones.available.names[0]
  size              = 50
  type              = "gp3"
  iops              = 3000
  throughput        = 250
  encrypted         = true

  tags = merge(var.tags, {
    Name     = "rahbar-postgres-data-gp3"
    Workload = "postgresql-primary"
    Tier     = "isolated-db"
  })
}
TF

grep -q "postgres_volume_id" "$MODULE/outputs.tf" || cat >> "$MODULE/outputs.tf" <<'TF'

output "postgres_volume_id" {
  value = aws_ebs_volume.postgres_data.id
}
TF

grep -q "postgres_volume_id" "$ENV/outputs.tf" || cat >> "$ENV/outputs.tf" <<'TF'

output "postgres_volume_id" {
  value = module.compute.postgres_volume_id
}
TF

# 2. Apply & Capture Live gp3 EBS Volume Verification Evidence
echo "1. Deploying Encrypted High-IOPS gp3 EBS Volume..."
terraform -chdir="$ENV" validate
terraform -chdir="$ENV" apply -auto-approve

VOL_ID=$(terraform -chdir="$ENV" output -raw postgres_volume_id)

terraform -chdir="$ENV" state list > "$EVIDENCE/terraform-state-list.txt"
terraform -chdir="$ENV" output > "$EVIDENCE/terraform-outputs.txt"

{
  echo "======================================================================"
  echo "Rahbar Logistics - Track 3 / Task C3 PostgreSQL gp3 EBS Volume Proof"
  echo "Account: $ACCOUNT_ID | Region: $REGION | Volume ID: $VOL_ID"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "======================================================================"
  echo ""
  echo "1. Dedicated PostgreSQL EBS Volume Specs (Type, IOPS, Throughput, Encryption):"
  aws ec2 describe-volumes \
    --volume-ids "$VOL_ID" \
    --query 'Volumes[0].{VolumeId:VolumeId,State:State,AZ:AvailabilityZone,Type:VolumeType,SizeGiB:Size,IOPS:Iops,ThroughputMBs:Throughput,Encrypted:Encrypted,KmsKeyId:KmsKeyId}' \
    --output table
} | tee "$EVIDENCE/c3-ebs-storage-verification.txt" "$TASK/evidence-c3.txt"

# 3. Generate Design Doc (gp3 vs io2 & EC2 Sizing), Diagram, Build & Teardown
cat > "$TASK/design.md" <<'MD'
# Task C3 — Architecture Decision Record: PostgreSQL Compute & `gp3` Storage

## 1. Context & Problem
Rahbar Logistics' PostgreSQL database requires predictable random IOPS for transactional order/tracking writes and high sequential throughput for nightly reconciliation queries, without over-provisioning storage capacity just to buy baseline IOPS.

## 2. Storage & Compute Decisions (`gp3` vs. `io2` & Instance Sizing)
- **`gp3` over `gp2` and `io2`:**
  - `gp2` ties IOPS to volume size (`3 IOPS/GiB`), forcing a 1 TB volume just to get 3,000 IOPS.
  - `gp3` provides **3,000 baseline IOPS** and **125–1,000 MB/s** independent of volume size at ~20% lower cost per GiB than `gp2`.
  - `io2` (Provisioned IOPS) is reserved for extreme >64,000 IOPS or sub-millisecond multi-attach workloads; for Rahbar's 3,000 IOPS / 250 MB/s target, `gp3` delivers identical performance at a fraction of the cost.
- **Instance Sizing Rationale:**
  - **Lab / Dev:** `t3.micro` / `t3.small` (burstable CPU credits, EBS-optimized by default).
  - **Production PostgreSQL:** Memory-optimized `r6i.large` (2 vCPU, 16 GiB RAM, dedicated EBS bandwidth) so hot indexes stay cached in `shared_buffers`.
- **Encryption at Rest:** KMS-encrypted (`encrypted = true`) using the regional default EBS key enforced in Task C1.
MD

cat > "$ROOT/diagrams/track-3-C3-postgres-storage.mmd" <<'MMD'
flowchart LR
    PG["PostgreSQL Node\n(r6i.large Prod / t3.micro Lab)"] -->|"EBS-Optimized Attachment"| VOL["Dedicated gp3 Volume\n(50 GiB | 3,000 IOPS | 250 MB/s | KMS Encrypted)"]
    VOL -.->|"Outperforms gp2 & saves ~70% vs io2"| COST["Cost-Optimized Predictable IOPS"]
MMD

cat > "$TASK/build.sh" <<'SH'
#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
terraform -chdir="$ROOT/environments/compute" apply -auto-approve
SH

cat > "$TASK/teardown.sh" <<'SH'
#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
terraform -chdir="$ROOT/environments/compute" destroy -auto-approve
SH

chmod +x "$TASK/build.sh" "$TASK/teardown.sh"

echo
echo "======================================================"
echo "C3 ONE-SHOT WORKFLOW COMPLETED SUCCESSFULLY!"
echo "======================================================"

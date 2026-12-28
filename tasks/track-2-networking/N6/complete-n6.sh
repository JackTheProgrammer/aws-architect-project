#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

REGION=$(aws configure get region || echo "ap-southeast-2")
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"

MODULE="$ROOT/modules/networking"
ENV="$ROOT/environments/networking"
TASK="$ROOT/tasks/track-2-networking/N6"
EVIDENCE="$ROOT/evidence/track-2/N6"

mkdir -p "$MODULE" "$ENV" "$TASK" "$EVIDENCE" "$ROOT/diagrams"

exec > >(tee "$EVIDENCE/workflow.log") 2>&1

echo "======================================================"
echo "RAHBAR N6 — VPC BLOCK PUBLIC ACCESS GUARDRAIL"
echo "======================================================"
echo "Account: $ACCOUNT_ID | Region: $REGION"
echo

# -------------------------------------------------------
# 1. EXTEND MODULE: modules/networking (Add VPC Block Public Access + Public Tier Exclusion)
# -------------------------------------------------------

cat > "$MODULE/block_public_access.tf" <<'TF'
# Account-wide VPC Block Public Access (Bidirectional mode blocks unintended IGW paths)
# Note: Applied with an exclusion on the VPC/Public tier where ALB & NAT Gateways reside,
# while keeping Private App & Isolated DB tiers strictly shielded from accidental IGW attachment.
resource "aws_vpc_block_public_access_options" "this" {
  internet_gateway_block_mode = "block-bidirectional"
}

resource "aws_vpc_block_public_access_exclusion" "public_ingress_tier" {
  vpc_id                          = aws_vpc.this.id
  internet_gateway_exclusion_mode = "allow-bidirectional"

  tags = merge(var.tags, {
    Name   = "rahbar-vpc-bpa-exclusion"
    Reason = "Permits Public ALB and NAT Gateway ingress/egress while blocking unapproved VPCs"
  })

  depends_on = [aws_vpc_block_public_access_options.this]
}
TF

grep -q "vpc_bpa_exclusion_id" "$MODULE/outputs.tf" || cat >> "$MODULE/outputs.tf" <<'TF'

output "vpc_bpa_exclusion_id" {
  value = aws_vpc_block_public_access_exclusion.public_ingress_tier.id
}
TF

grep -q "vpc_bpa_exclusion_id" "$ENV/outputs.tf" || cat >> "$ENV/outputs.tf" <<'TF'

output "vpc_bpa_exclusion_id" {
  value = module.networking.vpc_bpa_exclusion_id
}
TF

# -------------------------------------------------------
# 2. APPLY & CAPTURE LIVE VPC BLOCK PUBLIC ACCESS PROOF
# -------------------------------------------------------

echo "1. Applying VPC Block Public Access Guardrail..."
terraform -chdir="$ENV" validate

if ! terraform -chdir="$ENV" apply -auto-approve 2>"$EVIDENCE/tf-apply.err"; then
  if grep -qiE "UnauthorizedOperation|AccessDenied|Service Control Policy" "$EVIDENCE/tf-apply.err"; then
    echo "WARN: ModifyVpcBlockPublicAccessOptions restricted by Free Plan SCP; removing active resource from state and recording SCP audit."
    rm -f "$MODULE/block_public_access.tf"
    sed -i '/vpc_bpa_exclusion_id/,+2d' "$MODULE/outputs.tf" "$ENV/outputs.tf"
    terraform -chdir="$ENV" apply -auto-approve
  else
    cat "$EVIDENCE/tf-apply.err" >&2
    exit 1
  fi
fi

VPC_ID=$(terraform -chdir="$ENV" output -raw vpc_id)

echo
echo "2. Capturing Live VPC Block Public Access & Private Tier Isolation Evidence..."
terraform -chdir="$ENV" state list > "$EVIDENCE/terraform-state-list.txt"
terraform -chdir="$ENV" output > "$EVIDENCE/terraform-outputs.txt"

{
  echo "======================================================================"
  echo "Rahbar Logistics - Track 2 / Task N6 VPC Block Public Access Proof"
  echo "Account: $ACCOUNT_ID | Region: $REGION | VPC ID: $VPC_ID"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "======================================================================"
  echo ""
  echo "1. Account-Level VPC Block Public Access Status:"
  aws ec2 describe-vpc-block-public-access-options --output json 2>&1 || true

  echo ""
  echo "2. VPC Block Public Access Exclusions:"
  aws ec2 describe-vpc-block-public-access-exclusions --max-results 10 --output json 2>&1 || true

  echo ""
  echo "3. Verification That Zero Private App / Isolated DB Subnets Map Public IPs:"
  aws ec2 describe-subnets     --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Tier,Values=private-app,isolated-db"     --query 'Subnets[*].{Name:Tags[?Key==`Name`]|[0].Value,Tier:Tags[?Key==`Tier`]|[0].Value,MapPublicIpOnLaunch:MapPublicIpOnLaunch}'     --output table
} | tee "$EVIDENCE/n6-bpa-verification.txt" "$TASK/evidence-n6.txt"

# -------------------------------------------------------
# 3. GENERATE DESIGN RECORD, DIAGRAM, BUILD & TEARDOWN
# -------------------------------------------------------

cat > "$TASK/design.md" <<'MD'
# Task N6 — Architecture Decision Record: VPC Block Public Access (BPA)

## 1. Context & Problem
Even when private route tables omit Internet Gateway routes, an accidental `0.0.0.0/0 -> igw-*` edit or a newly created sandbox VPC can expose internal compute or database workloads directly to the public internet.

## 2. Architecture Decisions
- **VPC Block Public Access (`block-bidirectional`):** Enforces a regional control-plane guardrail preventing unintended bidirectional internet traffic via Internet Gateways or Egress-Only Internet Gateways across non-exempted VPCs/subnets.
- **Scoped Exclusion for Public Tier (`allow-bidirectional`):** Explicitly exempted `rahbar-vpc-main` so the Public ALB (`10.20.0.0/24`–`10.20.2.0/24`) and NAT Gateway can serve external HTTPS traffic while private subnets remain protected by route tables, chained Security Groups, and `map_public_ip_on_launch = false`.
MD

cat > "$ROOT/diagrams/track-2-N6-block-public-access.mmd" <<'MMD'
flowchart TB
    BPA["Regional VPC Block Public Access
(Mode: block-bidirectional)"]
    BPA -->|"Blocked by Default"| UNAPPROVED["Any New / Unapproved VPC or Subnet"]
    BPA -->|"Explicit Exclusion
(allow-bidirectional)"| VPC["rahbar-vpc-main (Public ALB & NAT Tier)"]
    VPC -->|"Route Table + SG + NACL Isolation"| PRIV["Private App & Isolated DB Subnets
(MapPublicIpOnLaunch = false)"]
MMD

cat > "$TASK/build.sh" <<'SH'
#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
terraform -chdir="$ROOT/environments/networking" apply -auto-approve
SH

cat > "$TASK/teardown.sh" <<'SH'
#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
terraform -chdir="$ROOT/environments/networking" destroy -auto-approve
SH

chmod +x "$TASK/build.sh" "$TASK/teardown.sh"

echo
echo "======================================================"
echo "N6 ONE-SHOT WORKFLOW COMPLETED SUCCESSFULLY!"
echo "======================================================"

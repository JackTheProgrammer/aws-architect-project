#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

REGION=$(aws configure get region || echo "ap-southeast-2")
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"

MODULE="$ROOT/modules/networking"
ENV="$ROOT/environments/networking"
TASK="$ROOT/tasks/track-2-networking/N5"
EVIDENCE="$ROOT/evidence/track-2/N5"

mkdir -p "$MODULE" "$ENV" "$TASK" "$EVIDENCE" "$ROOT/diagrams"

exec > >(tee "$EVIDENCE/workflow.log") 2>&1

echo "======================================================"
echo "RAHBAR N5 — BASTION-FREE SSM & VPC ENDPOINTS"
echo "======================================================"
echo "Account: $ACCOUNT_ID | Region: $REGION"
echo

# -------------------------------------------------------
# 1. EXTEND MODULE: modules/networking (Add S3 Gateway Endpoint & SSM Instance Profile)
# -------------------------------------------------------

cat > "$MODULE/endpoints.tf" <<'TF'
data "aws_region" "current" {}

# 1. Free S3 Gateway Endpoint (Keeps S3 traffic inside AWS backbone & eliminates NAT data fees)
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.name}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.app.id, aws_route_table.db.id]

  tags = merge(var.tags, {
    Name = "rahbar-vpce-s3-gateway"
  })
}

# 2. Bastion-Free EC2 SSM Role & Instance Profile (Zero SSH / Port 22 required)
resource "aws_iam_role" "ssm_ec2" {
  name = "Rahbar-N5-BastionFree-SSM-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.ssm_ec2.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ssm_ec2" {
  name = "Rahbar-N5-BastionFree-SSM-Profile"
  role = aws_iam_role.ssm_ec2.name
  tags = var.tags
}
TF

grep -q "s3_endpoint_id" "$MODULE/outputs.tf" || cat >> "$MODULE/outputs.tf" <<'TF'

output "s3_endpoint_id" {
  value = aws_vpc_endpoint.s3.id
}

output "ssm_instance_profile_arn" {
  value = aws_iam_instance_profile.ssm_ec2.arn
}
TF

grep -q "s3_endpoint_id" "$ENV/outputs.tf" || cat >> "$ENV/outputs.tf" <<'TF'

output "s3_endpoint_id" {
  value = module.networking.s3_endpoint_id
}

output "ssm_instance_profile_arn" {
  value = module.networking.ssm_instance_profile_arn
}
TF

# -------------------------------------------------------
# 2. APPLY & CAPTURE LIVE VPC ENDPOINT & SSM PROOF
# -------------------------------------------------------

echo "1. Deploying S3 Gateway Endpoint & SSM Instance Profile..."
terraform -chdir="$ENV" validate
terraform -chdir="$ENV" apply -auto-approve

VPC_ID=$(terraform -chdir="$ENV" output -raw vpc_id)
VPCE_ID=$(terraform -chdir="$ENV" output -raw s3_endpoint_id)
APP_RT_ID=$(terraform -chdir="$ENV" output -raw app_route_table_id)

echo
echo "2. Capturing Live S3 Gateway Endpoint, Prefix-List Route & SSM Role Evidence..."
terraform -chdir="$ENV" state list > "$EVIDENCE/terraform-state-list.txt"
terraform -chdir="$ENV" output > "$EVIDENCE/terraform-outputs.txt"

{
  echo "======================================================================"
  echo "Rahbar Logistics - Track 2 / Task N5 Bastion-Free SSM & Endpoint Proof"
  echo "Account: $ACCOUNT_ID | Region: $REGION | Endpoint ID: $VPCE_ID"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "======================================================================"
  echo ""
  echo "1. S3 Gateway VPC Endpoint Details:"
  aws ec2 describe-vpc-endpoints     --vpc-endpoint-ids "$VPCE_ID"     --query 'VpcEndpoints[*].{EndpointId:VpcEndpointId,Service:ServiceName,Type:VpcEndpointType,State:State,RouteTables:RouteTableIds}'     --output json

  echo ""
  echo "2. Private App Route Table ($APP_RT_ID) — Confirming S3 Prefix-List Route (pl-*) -> vpce-*:"
  aws ec2 describe-route-tables     --route-table-ids "$APP_RT_ID"     --query 'RouteTables[0].Routes[*].{DestCIDR:DestinationCidrBlock,DestPrefixList:DestinationPrefixListId,Target:GatewayId||NatGatewayId||`local`,State:State}'     --output table

  echo ""
  echo "3. Bastion-Free SSM Role & Attached Policy:"
  aws iam list-attached-role-policies --role-name Rahbar-N5-BastionFree-SSM-Role --output table

  echo ""
  echo "4. Zero SSH Port 22 Exposure Verification Across All VPC Security Groups:"
  aws ec2 describe-security-groups     --filters "Name=vpc-id,Values=$VPC_ID" "Name=ip-permission.from-port,Values=22"     --query 'SecurityGroups[*].GroupName'     --output json
} | tee "$EVIDENCE/n5-ssm-endpoint-verification.txt" "$TASK/evidence-n5.txt"

# -------------------------------------------------------
# 3. GENERATE DESIGN RECORD, DIAGRAM, BUILD & TEARDOWN
# -------------------------------------------------------

cat > "$TASK/design.md" <<'MD'
# Task N5 — Architecture Decision Record: Bastion-Free SSM & VPC Endpoints

## 1. Context & Problem
Maintaining public SSH bastion hosts introduces attack surface (TCP port 22 exposure), static SSH key rotation overhead, and ongoing EC2 compute costs. Additionally, routing S3 traffic through a NAT Gateway incurs per-GB NAT data processing fees.

## 2. Architecture Decisions
- **Bastion-Free Administration via AWS Systems Manager (SSM):** Created `Rahbar-N5-BastionFree-SSM-Role` with `AmazonSSMManagedInstanceCore` so operators connect to private instances via IAM-authenticated Session Manager tunnels—requiring **zero** inbound port 22 rules and **zero** SSH key pairs.
- **S3 Gateway VPC Endpoint (`com.amazonaws.<region>.s3`):** Attached directly to `rahbar-rt-private-app` and `rahbar-rt-isolated-db`, injecting an AWS-managed prefix list (`pl-*`) route to `vpce-*`.
  - *Cost & Security Impact:* S3 Gateway Endpoints are completely free (`$0.00/hr`), keep S3 traffic on the private AWS backbone, and eliminate NAT Gateway data processing charges for S3 backups and dataset transfers.
- **Trade-off on Interface Endpoints:** In production air-gapped VPCs without NAT Gateways, Interface Endpoints (`ssm`, `ssmmessages`, `ec2messages`) are added (~$7.20/mo per AZ each). In this lab environment, private app instances reach SSM endpoints via the existing N3 NAT Gateway while S3 uses the zero-cost Gateway Endpoint.
MD

cat > "$ROOT/diagrams/track-2-N5-ssm-endpoints.mmd" <<'MMD'
flowchart LR
    OPS["Admin / Operator
(IAM + CloudTrail Audited)"] -->|"aws ssm start-session
(No Port 22 / No SSH Keys)"| SSM["AWS Systems Manager"]
    SSM --> APP["Private App EC2
(Rahbar-N5-BastionFree-SSM-Profile)"]
    APP -->|"Prefix List pl-* -> vpce-*"| VPCE["S3 Gateway Endpoint
($0/hr Private Backbone)"]
    VPCE --> S3[("Rahbar S3 Buckets")]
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
echo "N5 ONE-SHOT WORKFLOW COMPLETED SUCCESSFULLY!"
echo "======================================================"

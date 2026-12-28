#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

REGION=$(aws configure get region || echo "ap-southeast-2")
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"

MODULE="$ROOT/modules/networking"
ENV="$ROOT/environments/networking"
TASK="$ROOT/tasks/track-2-networking/N3"
EVIDENCE="$ROOT/evidence/track-2/N3"

mkdir -p "$MODULE" "$ENV" "$TASK" "$EVIDENCE" "$ROOT/diagrams"

exec > >(tee "$EVIDENCE/workflow.log") 2>&1

echo "======================================================"
echo "RAHBAR N3 — NAT GATEWAY EGRESS IMPLEMENTATION"
echo "======================================================"
echo "Account: $ACCOUNT_ID | Region: $REGION"
echo

# -------------------------------------------------------
# 1. EXTEND MODULE: modules/networking (Add Elastic IP, NAT Gateway & Private App Egress Route)
# -------------------------------------------------------

cat > "$MODULE/nat.tf" <<'TF'
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = merge(var.tags, {
    Name = "rahbar-nat-eip"
  })
}

resource "aws_nat_gateway" "this" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id

  tags = merge(var.tags, {
    Name = "rahbar-nat-gw"
  })

  depends_on = [aws_internet_gateway.this]
}

resource "aws_route" "app_nat_egress" {
  route_table_id         = aws_route_table.app.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this.id
}
TF

cat >> "$MODULE/outputs.tf" <<'TF'

output "nat_gateway_id" {
  value = aws_nat_gateway.this.id
}

output "nat_public_ip" {
  value = aws_eip.nat.public_ip
}
TF

cat >> "$ENV/outputs.tf" <<'TF'

output "nat_gateway_id" {
  value = module.networking.nat_gateway_id
}

output "nat_public_ip" {
  value = module.networking.nat_public_ip
}
TF

# -------------------------------------------------------
# 2. APPLY & CAPTURE LIVE NAT GATEWAY & ROUTING PROOF
# -------------------------------------------------------

echo "1. Deploying Elastic IP, NAT Gateway & Private App Egress Route..."
terraform -chdir="$ENV" validate
terraform -chdir="$ENV" apply -auto-approve

VPC_ID=$(terraform -chdir="$ENV" output -raw vpc_id)
NAT_ID=$(terraform -chdir="$ENV" output -raw nat_gateway_id)
APP_RT_ID=$(terraform -chdir="$ENV" output -raw app_route_table_id)
DB_RT_ID=$(terraform -chdir="$ENV" output -raw db_route_table_id)

echo
echo "2. Capturing Live NAT Gateway & Tier Isolation Evidence..."
terraform -chdir="$ENV" state list > "$EVIDENCE/terraform-state-list.txt"
terraform -chdir="$ENV" output > "$EVIDENCE/terraform-outputs.txt"

{
  echo "======================================================================"
  echo "Rahbar Logistics - Track 2 / Task N3 NAT Gateway Egress Verification"
  echo "Account: $ACCOUNT_ID | Region: $REGION | NAT ID: $NAT_ID"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "======================================================================"
  echo ""
  echo "1. NAT Gateway State & Public Elastic IP:"
  aws ec2 describe-nat-gateways     --nat-gateway-ids "$NAT_ID"     --query 'NatGateways[*].{NatId:NatGatewayId,State:State,SubnetId:SubnetId,PublicIp:NatGatewayAddresses[0].PublicIp,PrivateIp:NatGatewayAddresses[0].PrivateIp}'     --output table

  echo ""
  echo "2. Private App Route Table ($APP_RT_ID) — Must Have 0.0.0.0/0 -> NAT Gateway:"
  aws ec2 describe-route-tables     --route-table-ids "$APP_RT_ID"     --query 'RouteTables[0].Routes[*].{Destination:DestinationCidrBlock,Target:NatGatewayId||GatewayId||`local`,State:State}'     --output table

  echo ""
  echo "3. Isolated DB Route Table ($DB_RT_ID) — Must Have ZERO Internet/NAT Routes:"
  aws ec2 describe-route-tables     --route-table-ids "$DB_RT_ID"     --query 'RouteTables[0].Routes[*].{Destination:DestinationCidrBlock,Target:NatGatewayId||GatewayId||`local`,State:State}'     --output table
} | tee "$EVIDENCE/n3-nat-verification.txt" "$TASK/evidence-n3.txt"

# -------------------------------------------------------
# 3. GENERATE DESIGN RECORD, DIAGRAM, BUILD & TEARDOWN
# -------------------------------------------------------

cat > "$TASK/design.md" <<'MD'
# Task N3 — Architecture Decision Record: NAT Gateway Outbound Egress

## 1. Context & Problem
Private application instances in `10.20.10.0/24` – `10.20.12.0/24` need outbound internet access to pull OS security patches, Docker base images, and external API dependencies without receiving public IP addresses or allowing unsolicited inbound internet connections.

## 2. Architecture Decisions & Cost Trade-Offs
- **Single-AZ NAT Gateway (`rahbar-nat-gw`) for Lab/Dev:** Deployed one Elastic IP and NAT Gateway in Public Subnet A (`10.20.0.0/24`) feeding `rahbar-rt-private-app`.
  - *Trade-off:* A single NAT Gateway avoids 3x hourly NAT costs (~$32/month vs. ~$96/month) while providing full outbound connectivity across all 3 private app subnets. In production (`Env=prod`), one NAT Gateway per AZ is recommended to eliminate cross-AZ data transfer charges and single-AZ failure domains.
- **Database Tier Isolation Preserved:** `rahbar-rt-isolated-db` was intentionally excluded from NAT routing so PostgreSQL instances remain completely air-gapped from internet egress.
MD

cat > "$ROOT/diagrams/track-2-N3-nat-egress.mmd" <<'MMD'
flowchart LR
    APP["Private App Subnets
(10.20.10-12.0/24)"] -->|"0.0.0.0/0"| NAT["NAT Gateway + EIP
(Public Subnet A)"]
    NAT --> IGW["Internet Gateway"] --> INET(("Public Internet
(Outbound Only)"))
    DB["Isolated DB Subnets
(10.20.20-22.0/24)"] -.->|"Blocked (Local Only)"| NAT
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
echo "N3 ONE-SHOT WORKFLOW COMPLETED SUCCESSFULLY!"
echo "======================================================"

#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

REGION=$(aws configure get region || echo "ap-southeast-2")
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"

MODULE="$ROOT/modules/networking"
ENV="$ROOT/environments/networking"
TASK="$ROOT/tasks/track-2-networking/N8"
TRACK_DIR="$ROOT/tasks/track-2-networking"
EVIDENCE="$ROOT/evidence/track-2/N8"

exec > >(tee "$EVIDENCE/workflow.log") 2>&1

echo "======================================================"
echo "RAHBAR N8 — DUAL-STACK IPV6, EIGW & TRACK 2 WRAP-UP"
echo "======================================================"

# 1. Enable Amazon-provided /56 IPv6 CIDR on VPC
grep -q "assign_generated_ipv6_cidr_block" "$MODULE/main.tf" || \
  sed -i 's/enable_dns_hostnames = true/enable_dns_hostnames = true\n  assign_generated_ipv6_cidr_block = true/' "$MODULE/main.tf"

cat > "$MODULE/ipv6.tf" <<'TF'
resource "aws_egress_only_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = merge(var.tags, { Name = "rahbar-eigw" })
}

resource "aws_route" "public_ipv6_default" {
  route_table_id              = aws_route_table.public.id
  destination_ipv6_cidr_block = "::/0"
  gateway_id                  = aws_internet_gateway.this.id
}

resource "aws_route" "app_ipv6_egress" {
  route_table_id                  = aws_route_table.app.id
  destination_ipv6_cidr_block     = "::/0"
  egress_only_gateway_id = aws_egress_only_internet_gateway.this.id
}
TF

grep -q "vpc_ipv6_cidr" "$MODULE/outputs.tf" || cat >> "$MODULE/outputs.tf" <<'TF'

output "vpc_ipv6_cidr" {
  value = aws_vpc.this.ipv6_cidr_block
}

output "egress_only_igw_id" {
  value = aws_egress_only_internet_gateway.this.id
}
TF

grep -q "vpc_ipv6_cidr" "$ENV/outputs.tf" || cat >> "$ENV/outputs.tf" <<'TF'

output "vpc_ipv6_cidr" {
  value = module.networking.vpc_ipv6_cidr
}

output "egress_only_igw_id" {
  value = module.networking.egress_only_igw_id
}
TF

# 2. Apply & Capture Live Dual-Stack IPv6 & EIGW Evidence
terraform -chdir="$ENV" validate
terraform -chdir="$ENV" apply -auto-approve

VPC_ID=$(terraform -chdir="$ENV" output -raw vpc_id)
IPV6_CIDR=$(terraform -chdir="$ENV" output -raw vpc_ipv6_cidr)
EIGW_ID=$(terraform -chdir="$ENV" output -raw egress_only_igw_id)
APP_RT_ID=$(terraform -chdir="$ENV" output -raw app_route_table_id)
DB_RT_ID=$(terraform -chdir="$ENV" output -raw db_route_table_id)

terraform -chdir="$ENV" state list > "$EVIDENCE/terraform-state-list.txt"
terraform -chdir="$ENV" output > "$EVIDENCE/terraform-outputs.txt"

{
  echo "======================================================================"
  echo "Rahbar Logistics - Track 2 / Task N8 Dual-Stack IPv6 & EIGW Proof"
  echo "Account: $ACCOUNT_ID | Region: $REGION | VPC ID: $VPC_ID"
  echo "Assigned IPv6 /56 CIDR: $IPV6_CIDR | EIGW ID: $EIGW_ID"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "======================================================================"
  echo ""
  echo "1. VPC IPv6 CIDR Association:"
  aws ec2 describe-vpcs \
    --vpc-ids "$VPC_ID" \
    --query 'Vpcs[0].Ipv6CidrBlockAssociationSet[*].{AssocId:AssociationId,Ipv6Cidr:Ipv6CidrBlock,State:Ipv6CidrBlockState.State}' \
    --output table

  echo ""
  echo "2. Egress-Only Internet Gateway Details:"
  aws ec2 describe-egress-only-internet-gateways \
    --egress-only-internet-gateway-ids "$EIGW_ID" \
    --output json

  echo ""
  echo "3. Private App Route Table ($APP_RT_ID) — Confirming ::/0 -> EIGW:"
  aws ec2 describe-route-tables \
    --route-table-ids "$APP_RT_ID" \
    --query 'RouteTables[0].Routes[*].{IPv4Dest:DestinationCidrBlock,IPv6Dest:DestinationIpv6CidrBlock,Target:NatGatewayId||EgressOnlyInternetGatewayId||GatewayId||`local`,State:State}' \
    --output table

  echo ""
  echo "4. Isolated DB Route Table ($DB_RT_ID) — Confirming ZERO IPv4 or IPv6 Internet Routes:"
  aws ec2 describe-route-tables \
    --route-table-ids "$DB_RT_ID" \
    --query 'RouteTables[0].Routes[*].{IPv4Dest:DestinationCidrBlock,IPv6Dest:DestinationIpv6CidrBlock,Target:NatGatewayId||EgressOnlyInternetGatewayId||GatewayId||`local`,State:State}' \
    --output table
} | tee "$EVIDENCE/n8-ipv6-verification.txt" "$TASK/evidence-n8.txt"

# 3. Generate N8 Docs, Diagram & Track 2 Master Design Questions
cat > "$TASK/design.md" <<'MD'
# Task N8 — Architecture Decision Record: Dual-Stack IPv6 & Egress-Only IGW

## 1. Context & Problem
Dual-stack IPv6 future-proofs Rahbar Logistics' external endpoints while avoiding IPv4 public IPv4 hourly charges and NAT Gateway costs for IPv6 outbound traffic.

## 2. Architecture Decisions
- **Amazon-Provided `/56` IPv6 CIDR:** Assigned to `rahbar-vpc-main` for dual-stack IPv4/IPv6 support.
- **Egress-Only Internet Gateway (`rahbar-eigw`):** Attached to `rahbar-rt-private-app` (`::/0 -> eigw-*`), allowing private instances to initiate outbound IPv6 connections at `$0.00/hr` while statefully blocking unsolicited inbound IPv6 traffic.
- **Database Isolation:** `rahbar-rt-isolated-db` omits all `::/0` routes, keeping PostgreSQL air-gapped.
MD

cat > "$TRACK_DIR/design-questions.md" <<'MD'
# Track 2 — Master VPC Networking & Perimeter Security Design Questions

## 1. Why choose `10.20.0.0/16` and divide it into 9 `/24` subnets across 3 Availability Zones?
`10.20.0.0/16` provides 65,536 private IPv4 addresses without overlapping standard corporate networks (`192.168.0.0/16`) or future peered VPCs (`10.30.0.0/16`). Splitting into 3 tiers (`public`, `private-app`, `isolated-db`) across 3 AZs (`ap-southeast-2a/b/c`) guarantees single-AZ fault tolerance for Auto Scaling Groups and Multi-AZ RDS while leaving >85% of the `/16` space reserved for future ML/Kubernetes node groups.

## 2. How do Route Tables, Security Groups, and NACLs work together for defense-in-depth?
- **Route Tables (Layer 3 Routing):** Public subnets route `0.0.0.0/0` to the IGW; Private App subnets route `0.0.0.0/0` to the NAT Gateway and `::/0` to the Egress-Only IGW; Isolated DB subnets have strictly `local` routes only.
- **Security Groups (Stateful Instance Firewall):** Chain trust dynamically by ID (`rahbar-sg-alb` -> `rahbar-sg-app:8080` -> `rahbar-sg-db:5432`).
- **Network ACLs (Stateless Subnet Guardrail):** `rahbar-nacl-isolated-db` enforces hard CIDR boundaries (`10.20.8.0/21` only) on port `5432` and ephemeral ports (`1024–65535`).

## 3. Why replace SSH bastion hosts with AWS Systems Manager (SSM) and add an S3 Gateway Endpoint?
SSM Session Manager (`AmazonSSMManagedInstanceCore`) provides IAM-authenticated, CloudTrail-logged shell tunnels with zero open inbound port 22 rules and zero SSH keys. Pairing it with a free **S3 Gateway Endpoint** (`com.amazonaws.<region>.s3`) keeps S3 traffic on the private AWS backbone and eliminates NAT Gateway data processing charges.

## 4. How does VPC Block Public Access (N6) protect against human configuration errors?
Setting `internet_gateway_block_mode = "block-bidirectional"` at the regional account level blocks unintended IGW attachments across unapproved VPCs/subnets, while scoping an explicit `allow-bidirectional` exclusion strictly to `rahbar-vpc-main` for the Public ALB and NAT Gateway.

## 5. How does IPv6 outbound egress (N8) differ architecturally and financially from IPv4 outbound egress (N3)?
Private IPv4 addresses require a stateful **NAT Gateway** with a public Elastic IP (~$32/month + data fees). IPv6 addresses are globally unique, so private subnets use a **free Egress-Only Internet Gateway (`eigw`)** that allows outbound IPv6 traffic while statefully dropping unsolicited inbound IPv6 connections.
MD

cat > "$ROOT/diagrams/track-2-N8-dual-stack-ipv6.mmd" <<'MMD'
flowchart LR
    PUB["Public Subnets (Dual-Stack IPv4/IPv6)"] -->|"0.0.0.0/0 & ::/0"| IGW["Internet Gateway (Bidirectional)"]
    APP["Private App Subnets (Dual-Stack)"] -->|"0.0.0.0/0"| NAT["NAT Gateway (IPv4 Outbound)"]
    APP -->|"::/0"| EIGW["Egress-Only IGW ($0/hr IPv6 Outbound)"]
    DB["Isolated DB Subnets"] -.->|"Local VPC Only"| LOCAL["10.20.0.0/16 Local"]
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

# 4. Clean Teardown (Stops NAT Gateway hourly billing immediately!)
echo
echo "3. Tearing down Track 2 Networking resources (stopping NAT Gateway hourly billing)..."
terraform -chdir="$ENV" destroy -auto-approve

echo
echo "======================================================"
echo "N8 & ENTIRE TRACK 2 COMPLETED & CLEANLY TORN DOWN!"
echo "======================================================"

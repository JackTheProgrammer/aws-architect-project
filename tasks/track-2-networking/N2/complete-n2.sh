#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

REGION=$(aws configure get region || echo "ap-southeast-2")
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"

MODULE="$ROOT/modules/networking"
ENV="$ROOT/environments/networking"
TASK="$ROOT/tasks/track-2-networking/N2"
EVIDENCE="$ROOT/evidence/track-2/N2"

mkdir -p "$MODULE" "$ENV" "$TASK" "$EVIDENCE" "$ROOT/diagrams"

exec > >(tee "$EVIDENCE/workflow.log") 2>&1

echo "======================================================"
echo "RAHBAR N2 — 3-TIER ROUTE TABLES IMPLEMENTATION"
echo "======================================================"
echo "Account: $ACCOUNT_ID | Region: $REGION"
echo

# -------------------------------------------------------
# 1. EXTEND MODULE: modules/networking (Add N2 Route Tables & Associations)
# -------------------------------------------------------

cat > "$MODULE/routes.tf" <<'TF'
# 1. Public Route Table (Routes 0.0.0.0/0 -> Internet Gateway)
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  tags = merge(var.tags, {
    Name = "rahbar-rt-public"
    Tier = "public"
  })
}

resource "aws_route_table_association" "public" {
  count          = 3
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# 2. Private App Route Table (Local VPC routing; NAT egress added in N3)
resource "aws_route_table" "app" {
  vpc_id = aws_vpc.this.id

  tags = merge(var.tags, {
    Name = "rahbar-rt-private-app"
    Tier = "private-app"
  })
}

resource "aws_route_table_association" "app" {
  count          = 3
  subnet_id      = aws_subnet.app[count.index].id
  route_table_id = aws_route_table.app.id
}

# 3. Isolated DB Route Table (Strictly local VPC traffic only — zero internet route)
resource "aws_route_table" "db" {
  vpc_id = aws_vpc.this.id

  tags = merge(var.tags, {
    Name = "rahbar-rt-isolated-db"
    Tier = "isolated-db"
  })
}

resource "aws_route_table_association" "db" {
  count          = 3
  subnet_id      = aws_subnet.db[count.index].id
  route_table_id = aws_route_table.db.id
}
TF

cat >> "$MODULE/outputs.tf" <<'TF'

output "public_route_table_id" {
  value = aws_route_table.public.id
}

output "app_route_table_id" {
  value = aws_route_table.app.id
}

output "db_route_table_id" {
  value = aws_route_table.db.id
}
TF

cat >> "$ENV/outputs.tf" <<'TF'

output "public_route_table_id" {
  value = module.networking.public_route_table_id
}

output "app_route_table_id" {
  value = module.networking.app_route_table_id
}

output "db_route_table_id" {
  value = module.networking.db_route_table_id
}
TF

# -------------------------------------------------------
# 2. APPLY & CAPTURE LIVE ROUTE TABLE VERIFICATION
# -------------------------------------------------------

echo "1. Applying 3-Tier Route Tables & Subnet Associations..."
terraform -chdir="$ENV" validate
terraform -chdir="$ENV" apply -auto-approve

VPC_ID=$(terraform -chdir="$ENV" output -raw vpc_id)

echo
echo "2. Capturing Live Route Tables & Associations Evidence..."
terraform -chdir="$ENV" state list > "$EVIDENCE/terraform-state-list.txt"
terraform -chdir="$ENV" output > "$EVIDENCE/terraform-outputs.txt"

{
  echo "======================================================================"
  echo "Rahbar Logistics - Track 2 / Task N2 Route Table Verification"
  echo "Account: $ACCOUNT_ID | Region: $REGION | VPC ID: $VPC_ID"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "======================================================================"
  echo ""
  echo "1. Custom Route Tables & Routes:"
  aws ec2 describe-route-tables     --filters "Name=vpc-id,Values=$VPC_ID"     --query 'RouteTables[*].{Name:Tags[?Key==`Name`]|[0].Value,RouteTableId:RouteTableId,Routes:Routes[*].{Dest:DestinationCidrBlock,Target:GatewayId||NatGatewayId||`local`},AssocCount:length(Associations)}'     --output json

  echo ""
  echo "2. Subnet-to-Route-Table Association Summary:"
  aws ec2 describe-route-tables     --filters "Name=vpc-id,Values=$VPC_ID"     --query 'RouteTables[?length(Associations[?SubnetId!=null]) > `0`].{RouteTable:Tags[?Key==`Name`]|[0].Value,Tier:Tags[?Key==`Tier`]|[0].Value,Subnets:Associations[*].SubnetId}'     --output table
} | tee "$EVIDENCE/n2-routes-verification.txt" "$TASK/evidence-n2.txt"

# -------------------------------------------------------
# 3. GENERATE DESIGN RECORD, DIAGRAM, BUILD & TEARDOWN
# -------------------------------------------------------

cat > "$TASK/design.md" <<'MD'
# Task N2 — Architecture Decision Record: 3-Tier Route Tables

## 1. Context & Problem
By default, all subnets in a new VPC inherit the main route table. Sharing a single route table across public and private tiers risks accidental internet exposure if an Internet Gateway route is added.

## 2. Architecture Decisions
- **Explicit Per-Tier Route Tables:** Created three dedicated custom route tables (`rahbar-rt-public`, `rahbar-rt-private-app`, `rahbar-rt-isolated-db`) and explicitly associated every subnet so nothing relies on the implicit main route table.
- **Public Tier (`rahbar-rt-public`):** Routes `0.0.0.0/0` to `rahbar-igw` for internet-facing load balancers and NAT Gateways.
- **Private App Tier (`rahbar-rt-private-app`):** Separated from public and DB tiers so outbound NAT routing can be attached without exposing the DB tier.
- **Isolated DB Tier (`rahbar-rt-isolated-db`):** Strictly local VPC routing (`10.20.0.0/16 -> local`) with zero internet or NAT routes—ensuring PostgreSQL databases cannot initiate or receive internet traffic.
MD

cat > "$ROOT/diagrams/track-2-N2-routing.mmd" <<'MMD'
flowchart LR
    PUB["Public Subnets (3 AZs)"] --> RTPUB["rahbar-rt-public
(10.20.0.0/16 -> local, 0.0.0.0/0 -> IGW)"]
    APP["Private App Subnets (3 AZs)"] --> RTAPP["rahbar-rt-private-app
(10.20.0.0/16 -> local)"]
    DB["Isolated DB Subnets (3 AZs)"] --> RTDB["rahbar-rt-isolated-db
(10.20.0.0/16 -> local ONLY)"]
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
echo "N2 ONE-SHOT WORKFLOW COMPLETED SUCCESSFULLY!"
echo "======================================================"

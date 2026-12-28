#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

REGION=$(aws configure get region || echo "ap-southeast-2")
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"

MODULE="$ROOT/modules/networking"
ENV="$ROOT/environments/networking"
TASK="$ROOT/tasks/track-2-networking/N4"
EVIDENCE="$ROOT/evidence/track-2/N4"

mkdir -p "$MODULE" "$ENV" "$TASK" "$EVIDENCE" "$ROOT/diagrams"

exec > >(tee "$EVIDENCE/workflow.log") 2>&1

echo "======================================================"
echo "RAHBAR N4 — SECURITY GROUPS, NACLS & VPC FLOW LOGS"
echo "======================================================"
echo "Account: $ACCOUNT_ID | Region: $REGION"
echo

# -------------------------------------------------------
# 1. EXTEND MODULE: modules/networking (Chained Security Groups, DB NACL & VPC Flow Logs)
# -------------------------------------------------------

cat > "$MODULE/security.tf" <<'TF'
# -------------------------------------------------------
# A. Chained Security Groups (ALB -> App -> DB)
# -------------------------------------------------------

# 1. Public ALB Security Group (Allows HTTP/HTTPS from Internet)
resource "aws_security_group" "alb" {
  name        = "rahbar-sg-alb"
  description = "Allows inbound HTTP/HTTPS from internet to ALB"
  vpc_id      = aws_vpc.this.id

  ingress {
    description = "HTTPS from Internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTP from Internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.tags, { Name = "rahbar-sg-alb" })
}

# 2. Private App Security Group (Accepts traffic ONLY from ALB SG on port 8080)
resource "aws_security_group" "app" {
  name        = "rahbar-sg-app"
  description = "Allows inbound app traffic strictly from ALB SG"
  vpc_id      = aws_vpc.this.id

  ingress {
    description     = "App port 8080 from ALB SG only"
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.tags, { Name = "rahbar-sg-app" })
}

# 3. Isolated DB Security Group (Accepts PostgreSQL 5432 ONLY from App SG)
resource "aws_security_group" "db" {
  name        = "rahbar-sg-db"
  description = "Allows inbound PostgreSQL 5432 strictly from App SG"
  vpc_id      = aws_vpc.this.id

  ingress {
    description     = "PostgreSQL 5432 from App SG only"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }

  egress {
    description = "Allow responses within VPC only"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.vpc_cidr]
  }

  tags = merge(var.tags, { Name = "rahbar-sg-db" })
}

# -------------------------------------------------------
# B. Stateless Subnet NACL for Isolated DB Tier
# -------------------------------------------------------

resource "aws_network_acl" "db" {
  vpc_id     = aws_vpc.this.id
  subnet_ids = aws_subnet.db[*].id

  # Allow inbound PostgreSQL 5432 strictly from App Subnets (10.20.10.0/24 - 10.20.12.0/24)
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.20.8.0/21"
    from_port  = 5432
    to_port    = 5432
  }

  # Allow ephemeral return traffic from App Subnets
  ingress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "10.20.8.0/21"
    from_port  = 1024
    to_port    = 65535
  }

  # Explicit Deny all other inbound traffic (blocks Public tier 10.20.0.0/22)
  ingress {
    protocol   = "-1"
    rule_no    = 200
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  # Allow outbound ephemeral responses to App Subnets
  egress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.20.8.0/21"
    from_port  = 1024
    to_port    = 65535
  }

  # Explicit Deny all other outbound traffic
  egress {
    protocol   = "-1"
    rule_no    = 200
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = merge(var.tags, { Name = "rahbar-nacl-isolated-db" })
}

# -------------------------------------------------------
# C. VPC Flow Logs (REJECT + ACCEPT Traffic Auditing)
# -------------------------------------------------------

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/rahbar-flow-logs"
  retention_in_days = 7
  tags              = var.tags
}

resource "aws_iam_role" "flow_logs_role" {
  name = "Rahbar-N4-VPC-FlowLogs-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "vpc-flow-logs.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = var.tags
}

resource "aws_iam_role_policy" "flow_logs_policy" {
  name = "Rahbar-N4-VPC-FlowLogs-Policy"
  role = aws_iam_role.flow_logs_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:PutLogEvents",
        "logs:DescribeLogGroups",
        "logs:DescribeLogStreams"
      ]
      Resource = "*"
    }]
  })
}

resource "aws_flow_log" "this" {
  iam_role_arn    = aws_iam_role.flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.this.id

  tags = merge(var.tags, { Name = "rahbar-vpc-flow-log" })
}
TF

grep -q "db_nacl_id" "$MODULE/outputs.tf" || cat >> "$MODULE/outputs.tf" <<'TF'

output "security_group_ids" {
  value = {
    alb = aws_security_group.alb.id
    app = aws_security_group.app.id
    db  = aws_security_group.db.id
  }
}

output "db_nacl_id" {
  value = aws_network_acl.db.id
}

output "vpc_flow_log_id" {
  value = aws_flow_log.this.id
}
TF

grep -q "db_nacl_id" "$ENV/outputs.tf" || cat >> "$ENV/outputs.tf" <<'TF'

output "security_group_ids" {
  value = module.networking.security_group_ids
}

output "db_nacl_id" {
  value = module.networking.db_nacl_id
}

output "vpc_flow_log_id" {
  value = module.networking.vpc_flow_log_id
}
TF

# -------------------------------------------------------
# 2. APPLY & CAPTURE LIVE SECURITY GROUPS, NACL & FLOW LOGS PROOF
# -------------------------------------------------------

echo "1. Deploying Security Groups, DB NACL & VPC Flow Logs..."
terraform -chdir="$ENV" validate
terraform -chdir="$ENV" apply -auto-approve

VPC_ID=$(terraform -chdir="$ENV" output -raw vpc_id)
DB_NACL_ID=$(terraform -chdir="$ENV" output -raw db_nacl_id)
FLOW_ID=$(terraform -chdir="$ENV" output -raw vpc_flow_log_id)

echo
echo "2. Capturing Live Defense-in-Depth Verification Evidence..."
terraform -chdir="$ENV" state list > "$EVIDENCE/terraform-state-list.txt"
terraform -chdir="$ENV" output > "$EVIDENCE/terraform-outputs.txt"

{
  echo "======================================================================"
  echo "Rahbar Logistics - Track 2 / Task N4 Defense-in-Depth Verification"
  echo "Account: $ACCOUNT_ID | Region: $REGION | VPC ID: $VPC_ID"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "======================================================================"
  echo ""
  echo "1. Chained Security Groups (SG-to-SG Referencing):"
  aws ec2 describe-security-groups     --filters "Name=vpc-id,Values=$VPC_ID" "Name=group-name,Values=rahbar-sg-*"     --query 'SecurityGroups[*].{Name:GroupName,Id:GroupId,Ingress:IpPermissions[*].{From:FromPort,To:ToPort,Proto:IpProtocol,SourceSG:UserIdGroupPairs[0].GroupId,SourceCIDR:IpRanges[0].CidrIp}}'     --output json

  echo ""
  echo "2. Isolated DB Subnet NACL Rules ($DB_NACL_ID):"
  aws ec2 describe-network-acls     --network-acl-ids "$DB_NACL_ID"     --query 'NetworkAcls[0].Entries[?RuleNumber < `32767`].{Rule:RuleNumber,Egress:Egress,Proto:Protocol,Action:RuleAction,CIDR:CidrBlock,Ports:PortRange}'     --output table

  echo ""
  echo "3. VPC Flow Logs Status ($FLOW_ID):"
  aws ec2 describe-flow-logs     --flow-log-ids "$FLOW_ID"     --query 'FlowLogs[*].{FlowLogId:FlowLogId,Status:FlowLogStatus,TrafficType:TrafficType,Destination:LogGroupName}'     --output table
} | tee "$EVIDENCE/n4-security-verification.txt" "$TASK/evidence-n4.txt"

# -------------------------------------------------------
# 3. GENERATE DESIGN RECORD, DIAGRAM, BUILD & TEARDOWN
# -------------------------------------------------------

cat > "$TASK/design.md" <<'MD'
# Task N4 — Architecture Decision Record: Defense-in-Depth Security & Flow Logs

## 1. Context & Problem
Relying solely on perimeter firewalls allows lateral movement if an internet-facing load balancer or application container is compromised. Rahbar Logistics requires stateful SG-to-SG chaining, stateless subnet NACL guardrails, and full VPC packet flow logging.

## 2. Architecture Decisions
- **Stateful Chained Security Groups:**
  - `rahbar-sg-alb`: Accepts TCP `80`/`443` from `0.0.0.0/0`.
  - `rahbar-sg-app`: Accepts TCP `8080` **only** from `rahbar-sg-alb` (no CIDR-based ingress).
  - `rahbar-sg-db`: Accepts PostgreSQL TCP `5432` **only** from `rahbar-sg-app`.
- **Stateless Subnet NACL (`rahbar-nacl-isolated-db`):** Applied to all 3 DB subnets as a second layer of defense—explicitly permitting TCP `5432` and ephemeral ports (`1024-65535`) strictly from the App tier CIDR (`10.20.8.0/21`) and denying all other traffic.
- **VPC Flow Logs (`rahbar-vpc-flow-log`):** Captures `ALL` (both `ACCEPT` and `REJECT`) ENI traffic into CloudWatch Logs (`/aws/vpc/rahbar-flow-logs`, 7-day retention) for forensic auditing.
MD

cat > "$ROOT/diagrams/track-2-N4-defense-in-depth.mmd" <<'MMD'
flowchart LR
    INET(("Internet")) -->|"80/443"| ALB["SG: rahbar-sg-alb"]
    ALB -->|"8080 (SG Ref)"| APP["SG: rahbar-sg-app
(10.20.10-12.0/24)"]
    APP -->|"5432 (SG + NACL)"| DB["NACL + SG: rahbar-sg-db
(10.20.20-22.0/24)"]
    VPC["All VPC ENIs"] -.->|"Flow Logs (ALL)"| CW["CloudWatch Logs
/aws/vpc/rahbar-flow-logs"]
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
echo "N4 ONE-SHOT WORKFLOW COMPLETED SUCCESSFULLY!"
echo "======================================================"

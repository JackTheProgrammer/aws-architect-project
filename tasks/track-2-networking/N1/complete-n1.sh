#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

REGION=$(aws configure get region || echo "ap-southeast-2")
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"

MODULE="$ROOT/modules/networking"
ENV="$ROOT/environments/networking"
TASK="$ROOT/tasks/track-2-networking/N1"
EVIDENCE="$ROOT/evidence/track-2/N1"

mkdir -p "$MODULE" "$ENV" "$TASK" "$EVIDENCE" "$ROOT/diagrams" "$ROOT/docs"

exec > >(tee "$EVIDENCE/workflow.log") 2>&1

echo "======================================================"
echo "RAHBAR N1 — 3-AZ VPC & CIDR PLAN IMPLEMENTATION"
echo "======================================================"
echo "Account: $ACCOUNT_ID | Region: $REGION"
echo

# -------------------------------------------------------
# 1. MODULE: modules/networking (N1 Foundation: VPC, 9 Subnets across 3 AZs, IGW)
# -------------------------------------------------------

cat > "$MODULE/variables.tf" <<'TF'
variable "vpc_cidr" {
  description = "Primary IPv4 CIDR block for Rahbar Logistics VPC."
  type        = string
  default     = "10.20.0.0/16"
}

variable "azs" {
  description = "Three Availability Zones for multi-AZ high availability."
  type        = list(string)
}

variable "public_subnet_cidrs" {
  description = "Three /24 public subnets (one per AZ) for ALB and NAT Gateways."
  type        = list(string)
  default     = ["10.20.0.0/24", "10.20.1.0/24", "10.20.2.0/24"]
}

variable "app_subnet_cidrs" {
  description = "Three /24 private application subnets (one per AZ) for EC2/ECS workloads."
  type        = list(string)
  default     = ["10.20.10.0/24", "10.20.11.0/24", "10.20.12.0/24"]
}

variable "db_subnet_cidrs" {
  description = "Three /24 isolated database subnets (one per AZ) for PostgreSQL/RDS."
  type        = list(string)
  default     = ["10.20.20.0/24", "10.20.21.0/24", "10.20.22.0/24"]
}

variable "tags" {
  description = "Common resource tags."
  type        = map(string)
  default     = {}
}
TF

cat > "$MODULE/main.tf" <<'TF'
resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.tags, {
    Name = "rahbar-vpc-main"
  })
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = merge(var.tags, {
    Name = "rahbar-igw"
  })
}

resource "aws_subnet" "public" {
  count = 3

  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = var.azs[count.index]
  map_public_ip_on_launch = true

  tags = merge(var.tags, {
    Name = "rahbar-public-${var.azs[count.index]}"
    Tier = "public"
  })
}

resource "aws_subnet" "app" {
  count = 3

  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.app_subnet_cidrs[count.index]
  availability_zone       = var.azs[count.index]
  map_public_ip_on_launch = false

  tags = merge(var.tags, {
    Name = "rahbar-app-${var.azs[count.index]}"
    Tier = "private-app"
  })
}

resource "aws_subnet" "db" {
  count = 3

  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.db_subnet_cidrs[count.index]
  availability_zone       = var.azs[count.index]
  map_public_ip_on_launch = false

  tags = merge(var.tags, {
    Name = "rahbar-db-${var.azs[count.index]}"
    Tier = "isolated-db"
  })
}
TF

cat > "$MODULE/outputs.tf" <<'TF'
output "vpc_id" {
  value = aws_vpc.this.id
}

output "vpc_cidr" {
  value = aws_vpc.this.cidr_block
}

output "internet_gateway_id" {
  value = aws_internet_gateway.this.id
}

output "public_subnet_ids" {
  value = aws_subnet.public[*].id
}

output "app_subnet_ids" {
  value = aws_subnet.app[*].id
}

output "db_subnet_ids" {
  value = aws_subnet.db[*].id
}
TF

cat > "$MODULE/README.md" <<'MD'
# Networking Module — Rahbar Logistics 3-AZ VPC

Provisions a 3-Availability-Zone, 3-tier VPC (`10.20.0.0/16`) with 9 non-overlapping `/24` subnets:
- **Public Tier (`10.20.0.0/24` – `10.20.2.0/24`):** Load balancers & NAT Gateways
- **App Tier (`10.20.10.0/24` – `10.20.12.0/24`):** Private application servers
- **DB Tier (`10.20.20.0/24` – `10.20.22.0/24`):** Isolated PostgreSQL databases
MD

# -------------------------------------------------------
# 2. ENVIRONMENT: environments/networking
# -------------------------------------------------------

cat > "$ENV/versions.tf" <<'TF'
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}
TF

cat > "$ENV/providers.tf" <<'TF'
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "aws-architect-project"
      Track       = "track-2"
      Task        = "N1"
      ManagedBy   = "Terraform"
      Environment = "lab"
    }
  }
}
TF

cat > "$ENV/variables.tf" <<'TF'
variable "aws_region" {
  type    = string
  default = "ap-southeast-2"
}
TF

cat > "$ENV/main.tf" <<'TF'
data "aws_availability_zones" "available" {
  state = "available"
}

module "networking" {
  source = "../../modules/networking"

  azs = slice(data.aws_availability_zones.available.names, 0, 3)

  tags = {
    Project = "aws-architect-project"
    Track   = "track-2"
    Task    = "N1"
  }
}
TF

cat > "$ENV/outputs.tf" <<'TF'
output "vpc_id" {
  value = module.networking.vpc_id
}

output "vpc_cidr" {
  value = module.networking.vpc_cidr
}

output "internet_gateway_id" {
  value = module.networking.internet_gateway_id
}

output "public_subnet_ids" {
  value = module.networking.public_subnet_ids
}

output "app_subnet_ids" {
  value = module.networking.app_subnet_ids
}

output "db_subnet_ids" {
  value = module.networking.db_subnet_ids
}
TF

cat > "$ENV/terraform.tfvars" <<TFVARS
aws_region = "$REGION"
TFVARS

# -------------------------------------------------------
# 3. DEPLOY & CAPTURE LIVE AWS CLI EVIDENCE
# -------------------------------------------------------

echo "1. Deploying 3-AZ VPC, 9 Subnets, and Internet Gateway..."
terraform -chdir="$ENV" init -input=false
terraform -chdir="$ENV" validate
terraform -chdir="$ENV" apply -auto-approve

VPC_ID=$(terraform -chdir="$ENV" output -raw vpc_id)
IGW_ID=$(terraform -chdir="$ENV" output -raw internet_gateway_id)

echo
echo "2. Capturing Live VPC, Subnet & IGW Verification Evidence..."
terraform -chdir="$ENV" state list > "$EVIDENCE/terraform-state-list.txt"
terraform -chdir="$ENV" output > "$EVIDENCE/terraform-outputs.txt"

{
  echo "======================================================================"
  echo "Rahbar Logistics - Track 2 / Task N1 VPC & Subnet Verification"
  echo "Account: $ACCOUNT_ID | Region: $REGION | VPC ID: $VPC_ID"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "======================================================================"
  echo ""
  echo "1. VPC Details (DNS Hostnames & DNS Support Enabled):"
  aws ec2 describe-vpcs     --vpc-ids "$VPC_ID"     --query 'Vpcs[*].{VpcId:VpcId,CidrBlock:CidrBlock,State:State,IsDefault:IsDefault}'     --output table

  aws ec2 describe-vpc-attribute --vpc-id "$VPC_ID" --attribute enableDnsHostnames --output json
  aws ec2 describe-vpc-attribute --vpc-id "$VPC_ID" --attribute enableDnsSupport --output json

  echo ""
  echo "2. Internet Gateway Attachment:"
  aws ec2 describe-internet-gateways     --internet-gateway-ids "$IGW_ID"     --query 'InternetGateways[*].{IGW:InternetGatewayId,AttachedVpc:Attachments[0].VpcId,State:Attachments[0].State}'     --output table

  echo ""
  echo "3. All 9 Subnets Across 3 Availability Zones:"
  aws ec2 describe-subnets     --filters "Name=vpc-id,Values=$VPC_ID"     --query 'sort_by(Subnets, &CidrBlock)[*].{Name:Tags[?Key==`Name`]|[0].Value,Tier:Tags[?Key==`Tier`]|[0].Value,AZ:AvailabilityZone,CIDR:CidrBlock,AvailableIPs:AvailableIpAddressCount,PublicIP:MapPublicIpOnLaunch}'     --output table
} | tee "$EVIDENCE/n1-vpc-verification.txt" "$TASK/evidence-n1.txt"

# -------------------------------------------------------
# 4. GENERATE IP PLAN, DESIGN DOC, DIAGRAM, BUILD & TEARDOWN
# -------------------------------------------------------

cat > "$ROOT/docs/ip-address-plan.md" <<'MD'
# Rahbar Logistics — IPv4 CIDR Address Plan (`10.20.0.0/16`)

Total VPC Capacity: **65,536 IPv4 addresses** (`10.20.0.0/16`), chosen to prevent CIDR overlap with on-premises networks (`192.168.0.0/16`) or future peer VPCs (`10.30.0.0/16`).

| Tier | AZ-1 (`ap-southeast-2a`) | AZ-2 (`ap-southeast-2b`) | AZ-3 (`ap-southeast-2c`) | Usable IPs / Subnet | Purpose |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Public** | `10.20.0.0/24` | `10.20.1.0/24` | `10.20.2.0/24` | 251 | ALB & NAT Gateways |
| **Private App** | `10.20.10.0/24` | `10.20.11.0/24` | `10.20.12.0/24` | 251 | Application EC2 / Containers |
| **Isolated DB** | `10.20.20.0/24` | `10.20.21.0/24` | `10.20.22.0/24` | 251 | PostgreSQL / RDS Databases |
| **Reserved** | `10.20.30.0/24` – `10.20.255.0/24` | — | — | ~58,000+ | Future Kubernetes / ML GPU nodes |
MD

cat > "$TASK/design.md" <<'MD'
# Task N1 — Architecture Decision Record: 3-AZ VPC & CIDR Design

## 1. Context & Problem
Rahbar Logistics requires a multi-Availability-Zone VPC capable of surviving a single-AZ outage while separating internet-facing load balancers, private compute tiers, and isolated PostgreSQL databases.

## 2. Architecture Decisions
- **VPC CIDR (`10.20.0.0/16`):** Provides 65,536 IPs with clean octet boundaries (`10.20.0.x` = Public, `10.20.1x.x` = App, `10.20.2x.x` = DB) and leaves >85% of the address space unallocated for future scaling.
- **3 Availability Zones:** Distributes 9 `/24` subnets evenly across 3 AZs (`a`, `b`, `c`) so Auto Scaling Groups and Multi-AZ databases maintain high availability.
- **DNS Resolution:** Enabled `enable_dns_support = true` and `enable_dns_hostnames = true` to support Private Hosted Zones and VPC Interface Endpoints in later tasks.
- **Public IP Mapping:** `map_public_ip_on_launch = true` enabled strictly on the 3 Public subnets and disabled (`false`) on all 6 Private App and DB subnets.
MD

cat > "$ROOT/diagrams/track-2-N1-vpc-layout.mmd" <<'MMD'
flowchart TB
    IGW["Internet Gateway (rahbar-igw)"] --- VPC["VPC: 10.20.0.0/16 (ap-southeast-2)"]
    subgraph VPC
        subgraph AZ1["AZ-1 (a)"]
            PUB1["Public: 10.20.0.0/24"]
            APP1["App: 10.20.10.0/24"]
            DB1["DB: 10.20.20.0/24"]
        end
        subgraph AZ2["AZ-2 (b)"]
            PUB2["Public: 10.20.1.0/24"]
            APP2["App: 10.20.11.0/24"]
            DB2["DB: 10.20.21.0/24"]
        end
        subgraph AZ3["AZ-3 (c)"]
            PUB3["Public: 10.20.2.0/24"]
            APP3["App: 10.20.12.0/24"]
            DB3["DB: 10.20.22.0/24"]
        end
    end
MMD

cat > "$TASK/build.sh" <<'SH'
#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
terraform -chdir="$ROOT/environments/networking" init
terraform -chdir="$ROOT/environments/networking" validate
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
echo "N1 ONE-SHOT WORKFLOW COMPLETED SUCCESSFULLY!"
echo "======================================================"

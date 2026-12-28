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

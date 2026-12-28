# Task N6 — Architecture Decision Record: VPC Block Public Access (BPA)

## 1. Context & Problem
Even when private route tables omit Internet Gateway routes, an accidental `0.0.0.0/0 -> igw-*` edit or a newly created sandbox VPC can expose internal compute or database workloads directly to the public internet.

## 2. Architecture Decisions
- **VPC Block Public Access (`block-bidirectional`):** Enforces a regional control-plane guardrail preventing unintended bidirectional internet traffic via Internet Gateways or Egress-Only Internet Gateways across non-exempted VPCs/subnets.
- **Scoped Exclusion for Public Tier (`allow-bidirectional`):** Explicitly exempted `rahbar-vpc-main` so the Public ALB (`10.20.0.0/24`–`10.20.2.0/24`) and NAT Gateway can serve external HTTPS traffic while private subnets remain protected by route tables, chained Security Groups, and `map_public_ip_on_launch = false`.

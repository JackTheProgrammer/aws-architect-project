# Task N1 — Architecture Decision Record: 3-AZ VPC & CIDR Design

## 1. Context & Problem
Rahbar Logistics requires a multi-Availability-Zone VPC capable of surviving a single-AZ outage while separating internet-facing load balancers, private compute tiers, and isolated PostgreSQL databases.

## 2. Architecture Decisions
- **VPC CIDR (`10.20.0.0/16`):** Provides 65,536 IPs with clean octet boundaries (`10.20.0.x` = Public, `10.20.1x.x` = App, `10.20.2x.x` = DB) and leaves >85% of the address space unallocated for future scaling.
- **3 Availability Zones:** Distributes 9 `/24` subnets evenly across 3 AZs (`a`, `b`, `c`) so Auto Scaling Groups and Multi-AZ databases maintain high availability.
- **DNS Resolution:** Enabled `enable_dns_support = true` and `enable_dns_hostnames = true` to support Private Hosted Zones and VPC Interface Endpoints in later tasks.
- **Public IP Mapping:** `map_public_ip_on_launch = true` enabled strictly on the 3 Public subnets and disabled (`false`) on all 6 Private App and DB subnets.

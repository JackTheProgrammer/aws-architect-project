# Task N2 — Architecture Decision Record: 3-Tier Route Tables

## 1. Context & Problem
By default, all subnets in a new VPC inherit the main route table. Sharing a single route table across public and private tiers risks accidental internet exposure if an Internet Gateway route is added.

## 2. Architecture Decisions
- **Explicit Per-Tier Route Tables:** Created three dedicated custom route tables (`rahbar-rt-public`, `rahbar-rt-private-app`, `rahbar-rt-isolated-db`) and explicitly associated every subnet so nothing relies on the implicit main route table.
- **Public Tier (`rahbar-rt-public`):** Routes `0.0.0.0/0` to `rahbar-igw` for internet-facing load balancers and NAT Gateways.
- **Private App Tier (`rahbar-rt-private-app`):** Separated from public and DB tiers so outbound NAT routing can be attached without exposing the DB tier.
- **Isolated DB Tier (`rahbar-rt-isolated-db`):** Strictly local VPC routing (`10.20.0.0/16 -> local`) with zero internet or NAT routes—ensuring PostgreSQL databases cannot initiate or receive internet traffic.

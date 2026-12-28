# Networking Module — Rahbar Logistics 3-AZ VPC

Provisions a 3-Availability-Zone, 3-tier VPC (`10.20.0.0/16`) with 9 non-overlapping `/24` subnets:
- **Public Tier (`10.20.0.0/24` – `10.20.2.0/24`):** Load balancers & NAT Gateways
- **App Tier (`10.20.10.0/24` – `10.20.12.0/24`):** Private application servers
- **DB Tier (`10.20.20.0/24` – `10.20.22.0/24`):** Isolated PostgreSQL databases

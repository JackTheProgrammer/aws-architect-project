# Rahbar Logistics — IPv4 CIDR Address Plan (`10.20.0.0/16`)

Total VPC Capacity: **65,536 IPv4 addresses** (`10.20.0.0/16`), chosen to prevent CIDR overlap with on-premises networks (`192.168.0.0/16`) or future peer VPCs (`10.30.0.0/16`).

| Tier | AZ-1 (`ap-southeast-2a`) | AZ-2 (`ap-southeast-2b`) | AZ-3 (`ap-southeast-2c`) | Usable IPs / Subnet | Purpose |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Public** | `10.20.0.0/24` | `10.20.1.0/24` | `10.20.2.0/24` | 251 | ALB & NAT Gateways |
| **Private App** | `10.20.10.0/24` | `10.20.11.0/24` | `10.20.12.0/24` | 251 | Application EC2 / Containers |
| **Isolated DB** | `10.20.20.0/24` | `10.20.21.0/24` | `10.20.22.0/24` | 251 | PostgreSQL / RDS Databases |
| **Reserved** | `10.20.30.0/24` – `10.20.255.0/24` | — | — | ~58,000+ | Future Kubernetes / ML GPU nodes |

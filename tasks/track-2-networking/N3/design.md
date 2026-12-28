# Task N3 — Architecture Decision Record: NAT Gateway Outbound Egress

## 1. Context & Problem
Private application instances in `10.20.10.0/24` – `10.20.12.0/24` need outbound internet access to pull OS security patches, Docker base images, and external API dependencies without receiving public IP addresses or allowing unsolicited inbound internet connections.

## 2. Architecture Decisions & Cost Trade-Offs
- **Single-AZ NAT Gateway (`rahbar-nat-gw`) for Lab/Dev:** Deployed one Elastic IP and NAT Gateway in Public Subnet A (`10.20.0.0/24`) feeding `rahbar-rt-private-app`.
  - *Trade-off:* A single NAT Gateway avoids 3x hourly NAT costs (~$32/month vs. ~$96/month) while providing full outbound connectivity across all 3 private app subnets. In production (`Env=prod`), one NAT Gateway per AZ is recommended to eliminate cross-AZ data transfer charges and single-AZ failure domains.
- **Database Tier Isolation Preserved:** `rahbar-rt-isolated-db` was intentionally excluded from NAT routing so PostgreSQL instances remain completely air-gapped from internet egress.

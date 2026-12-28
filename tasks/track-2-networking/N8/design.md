# Task N8 — Architecture Decision Record: Dual-Stack IPv6 & Egress-Only IGW

## 1. Context & Problem
Dual-stack IPv6 future-proofs Rahbar Logistics' external endpoints while avoiding IPv4 public IPv4 hourly charges and NAT Gateway costs for IPv6 outbound traffic.

## 2. Architecture Decisions
- **Amazon-Provided `/56` IPv6 CIDR:** Assigned to `rahbar-vpc-main` for dual-stack IPv4/IPv6 support.
- **Egress-Only Internet Gateway (`rahbar-eigw`):** Attached to `rahbar-rt-private-app` (`::/0 -> eigw-*`), allowing private instances to initiate outbound IPv6 connections at `$0.00/hr` while statefully blocking unsolicited inbound IPv6 traffic.
- **Database Isolation:** `rahbar-rt-isolated-db` omits all `::/0` routes, keeping PostgreSQL air-gapped.

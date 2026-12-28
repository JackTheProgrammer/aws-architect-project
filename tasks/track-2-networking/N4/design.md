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

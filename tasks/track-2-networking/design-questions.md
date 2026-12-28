# Track 2 — Master VPC Networking & Perimeter Security Design Questions

## 1. Why choose `10.20.0.0/16` and divide it into 9 `/24` subnets across 3 Availability Zones?
`10.20.0.0/16` provides 65,536 private IPv4 addresses without overlapping standard corporate networks (`192.168.0.0/16`) or future peered VPCs (`10.30.0.0/16`). Splitting into 3 tiers (`public`, `private-app`, `isolated-db`) across 3 AZs (`ap-southeast-2a/b/c`) guarantees single-AZ fault tolerance for Auto Scaling Groups and Multi-AZ RDS while leaving >85% of the `/16` space reserved for future ML/Kubernetes node groups.

## 2. How do Route Tables, Security Groups, and NACLs work together for defense-in-depth?
- **Route Tables (Layer 3 Routing):** Public subnets route `0.0.0.0/0` to the IGW; Private App subnets route `0.0.0.0/0` to the NAT Gateway and `::/0` to the Egress-Only IGW; Isolated DB subnets have strictly `local` routes only.
- **Security Groups (Stateful Instance Firewall):** Chain trust dynamically by ID (`rahbar-sg-alb` -> `rahbar-sg-app:8080` -> `rahbar-sg-db:5432`).
- **Network ACLs (Stateless Subnet Guardrail):** `rahbar-nacl-isolated-db` enforces hard CIDR boundaries (`10.20.8.0/21` only) on port `5432` and ephemeral ports (`1024–65535`).

## 3. Why replace SSH bastion hosts with AWS Systems Manager (SSM) and add an S3 Gateway Endpoint?
SSM Session Manager (`AmazonSSMManagedInstanceCore`) provides IAM-authenticated, CloudTrail-logged shell tunnels with zero open inbound port 22 rules and zero SSH keys. Pairing it with a free **S3 Gateway Endpoint** (`com.amazonaws.<region>.s3`) keeps S3 traffic on the private AWS backbone and eliminates NAT Gateway data processing charges.

## 4. How does VPC Block Public Access (N6) protect against human configuration errors?
Setting `internet_gateway_block_mode = "block-bidirectional"` at the regional account level blocks unintended IGW attachments across unapproved VPCs/subnets, while scoping an explicit `allow-bidirectional` exclusion strictly to `rahbar-vpc-main` for the Public ALB and NAT Gateway.

## 5. How does IPv6 outbound egress (N8) differ architecturally and financially from IPv4 outbound egress (N3)?
Private IPv4 addresses require a stateful **NAT Gateway** with a public Elastic IP (~$32/month + data fees). IPv6 addresses are globally unique, so private subnets use a **free Egress-Only Internet Gateway (`eigw`)** that allows outbound IPv6 traffic while statefully dropping unsolicited inbound IPv6 connections.

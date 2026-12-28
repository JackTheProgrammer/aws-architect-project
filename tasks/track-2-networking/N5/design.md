# Task N5 — Architecture Decision Record: Bastion-Free SSM & VPC Endpoints

## 1. Context & Problem
Maintaining public SSH bastion hosts introduces attack surface (TCP port 22 exposure), static SSH key rotation overhead, and ongoing EC2 compute costs. Additionally, routing S3 traffic through a NAT Gateway incurs per-GB NAT data processing fees.

## 2. Architecture Decisions
- **Bastion-Free Administration via AWS Systems Manager (SSM):** Created `Rahbar-N5-BastionFree-SSM-Role` with `AmazonSSMManagedInstanceCore` so operators connect to private instances via IAM-authenticated Session Manager tunnels—requiring **zero** inbound port 22 rules and **zero** SSH key pairs.
- **S3 Gateway VPC Endpoint (`com.amazonaws.<region>.s3`):** Attached directly to `rahbar-rt-private-app` and `rahbar-rt-isolated-db`, injecting an AWS-managed prefix list (`pl-*`) route to `vpce-*`.
  - *Cost & Security Impact:* S3 Gateway Endpoints are completely free (`$0.00/hr`), keep S3 traffic on the private AWS backbone, and eliminate NAT Gateway data processing charges for S3 backups and dataset transfers.
- **Trade-off on Interface Endpoints:** In production air-gapped VPCs without NAT Gateways, Interface Endpoints (`ssm`, `ssmmessages`, `ec2messages`) are added (~$7.20/mo per AZ each). In this lab environment, private app instances reach SSM endpoints via the existing N3 NAT Gateway while S3 uses the zero-cost Gateway Endpoint.

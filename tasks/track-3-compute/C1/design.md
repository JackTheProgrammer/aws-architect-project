# Task C1 — Architecture Decision Record: Compute Hardening Baseline

## 1. Context & Problem
Unencrypted EBS snapshots and IMDSv1 SSRF vulnerabilities are two of the most common cloud compute security breaches. Rahbar Logistics requires regional guardrails so every newly launched EC2 instance and EBS volume is hardened automatically.

## 2. Architecture Decisions
- **Default Regional EBS Encryption (`aws_ebs_encryption_by_default`):** Ensures all new EBS volumes and snapshots are encrypted at rest with AWS KMS (`alias/aws/ebs`) without requiring per-volume developer flags.
- **Account-Wide IMDSv2 Enforcement (`aws_ec2_instance_metadata_defaults`):** Enforces `http_tokens = "required"` and `http_put_response_hop_limit = 1` across the region so EC2 metadata credentials require session-oriented PUT tokens and cannot be stolen via SSRF or forwarded across container bridges.

# Track 3 — Master Compute, Storage, Scaling & Load Balancing Design Questions

## 1. Why enforce IMDSv2 and default EBS encryption at the regional account level (C1)?
Setting `http_tokens = "required"` and `http_put_response_hop_limit = 1` via `aws_ec2_instance_metadata_defaults` blocks Server-Side Request Forgery (SSRF) attacks from stealing IAM role credentials from EC2 metadata, even if a developer omits `metadata_options` in a future template. Enabling `aws_ebs_encryption_by_default` guarantees every EBS volume and snapshot is KMS-encrypted automatically.

## 2. How do Launch Templates + SSM Golden AMI lookups (C2) improve reliability over hardcoded AMIs?
Hardcoded AMI IDs break across regions and freeze OS security patches. Resolving the latest official Amazon Linux 2023 image dynamically ensures every ASG scale-out or rolling refresh boots with up-to-date kernel patches, enforced IMDSv2, encrypted `gp3` disks, and keyless IAM Instance Profiles.

## 3. Why choose `gp3` over `gp2` or `io2` for Rahbar Logistics' PostgreSQL storage (C3)?
`gp2` scales IOPS linearly with disk size (`3 IOPS/GiB`), forcing massive over-provisioning just to reach 3,000 IOPS. `gp3` includes **3,000 baseline IOPS** and allows independent throughput tuning (`250 MB/s`) on a compact `50 GiB` volume at ~20% lower cost per GiB than `gp2`, avoiding expensive `io2` provisioned IOPS charges until workloads exceed 16,000 IOPS.

## 4. How does combining AWS Backup vault copies with EBS Recycle Bin (C4) protect against ransomware and human error?
Automated daily backups copy encrypted snapshots to an isolated secondary vault (`rahbar-dr-secondary-vault`), while EBS Recycle Bin (`EBS_SNAPSHOT`, 7-day retention) intercepts accidental or malicious `DeleteSnapshot` API calls and holds snapshots in a recoverable soft-deleted state.

## 5. How do ASG Mixed Instances (C5), Rolling Instance Refresh (C7), and ALB Canary Routing (C8) work together?
- **Cost & Resilience (C5):** Keeping 1 On-Demand base instance plus 75% Spot capacity (`price-capacity-optimized` across `t3.micro` and `t3a.micro`) cuts compute spend by ~65% while preserving baseline availability.
- **Zero-Downtime Fleet Updates (C7):** `instance_refresh` replaces nodes in rolling batches while keeping `min_healthy_percentage = 90` and rolling back automatically if health checks fail.
- **Safe Traffic Shifting (C8):** Weighted ALB target groups (`90% v1-stable` / `10% v2-canary`) limit blast radius to 10% of requests during new releases and allow instant rollback (`100/0`) if CloudWatch 5xx alarms trigger.

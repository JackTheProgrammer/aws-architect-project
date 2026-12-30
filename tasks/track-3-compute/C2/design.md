# Task C2 — Architecture Decision Record: Golden AMI & Launch Template

## 1. Context & Problem
Hardcoding regional AMI IDs (`ami-0abc...`) breaks Terraform portability across AWS regions and leaves EC2 instances running outdated OS kernels. Furthermore, legacy Launch Configurations cannot be versioned or enforce modern IMDSv2/EBS defaults cleanly.

## 2. Architecture Decisions
- **Dynamic SSM Golden AMI Lookup:** Queried `/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64` via `aws_ssm_parameter` so Terraform automatically resolves the latest patched Amazon Linux 2023 image in any region.
- **Versioned EC2 Launch Template (`rahbar-app-lt-`):** Replaced legacy Launch Configurations with `aws_launch_template` (`update_default_version = true`), enforcing `t3.micro`, `IMDSv2` (`http_tokens = "required"`), encrypted `20 GB gp3` root volume, detailed CloudWatch monitoring, `Rahbar-I3-notes-api-Profile` keyless IAM role, and automated `/health` endpoint bootstrapping via `user_data`.

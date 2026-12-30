# Task C7 — Architecture Decision Record: Zero-Downtime Rolling Updates

## 1. Context & Problem
Updating the EC2 Launch Template (`v1` -> `v2` AMI or application bootstrap) does not automatically replace running instances in an Auto Scaling Group. Manually terminating instances risks simultaneous capacity drops and failed deployments without automated rollback.

## 2. Architecture Decisions
- **Automated ASG Instance Refresh (`strategy = "Rolling"`):** Configured declarative rolling replacements directly on `rahbar-app-asg`.
- **Availability Floor (`min_healthy_percentage = 90`):** Ensures at least 90% of desired fleet capacity stays healthy and serving traffic during every batch replacement.
- **Warmup & Auto-Rollback (`instance_warmup = 60`, `auto_rollback = true`):** Waits 60 seconds after launch before evaluating ALB/EC2 health checks; if new instances fail health checks or CloudWatch alarms breach, EC2 Auto Scaling automatically rolls back to the previous Launch Template version.

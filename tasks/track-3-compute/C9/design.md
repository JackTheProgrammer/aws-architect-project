# Task C9 — Architecture Decision Record: Compute & Scaling Game-Day Drills

## 1. Context & Problem
High-availability architectures must be tested under failure conditions before real customer incidents occur. Rahbar Logistics requires automated detection and rollback runbooks for bad canary deployments, unhealthy compute nodes, and Spot capacity interruptions.

## 2. Game-Day Scenarios & Mitigations Verified
1. **Scenario 1 — Bad Canary Release (`rahbar-c9-canary-5xx-spike`):**
   - *Detection:* CloudWatch alarm triggers when `HTTPCode_Target_5XX_Count > 5` within 60 seconds on `rahbar-tg-v2-canary`.
   - *Recovery:* Operator/automation shifts ALB listener weights from `90/10` to `100/0` (`v1-stable` / `v2-canary`), restoring healthy service in <5 seconds without redeploying AMIs.
2. **Scenario 2 — Instance / AZ Health Failure (`rahbar-c9-unhealthy-targets`):**
   - *Detection:* ALB `/health` check marks target unhealthy after two consecutive 15-second timeouts (`30s` total) and stops routing requests to that node.
   - *Recovery:* Auto Scaling Group terminates the unhealthy instance and launches a replacement node across the remaining healthy Availability Zones.
3. **Scenario 3 — Spot Instance Interruption:**
   - *Mitigation:* `on_demand_base_capacity = 1` keeps baseline capacity immune to Spot reclamation, while `price-capacity-optimized` across multiple instance families (`t3.micro`, `t3a.micro`) minimizes simultaneous Spot interruptions.

# Task C5 — Architecture Decision Record: Auto Scaling & Spot Mixed Instances

## 1. Context & Problem
Rahbar Logistics experiences predictable morning dispatch spikes alongside variable daytime API traffic. Running 100% On-Demand capacity overpays during idle hours, while running 100% Spot risks simultaneous capacity reclamation.

## 2. Architecture Decisions
- **Mixed Instances Policy (`on_demand_base_capacity = 1`, `25% On-Demand / 75% Spot`):** Guarantees a baseline On-Demand instance for baseline availability while fulfilling burst capacity from diversified Spot pools (`t3.micro`, `t3a.micro`) using `price-capacity-optimized` allocation—cutting compute costs by up to 60–70%.
- **Dynamic Target Tracking (`ASGAverageCPUUtilization = 70%`):** Automatically adds or removes instances proportionally to real-time CPU load.
- **Proactive Scheduled Scaling (`cron 0 1 * * MON-FRI`):** Pre-warms capacity before weekday morning courier dispatch peaks so cold-start boot times never impact API latency.

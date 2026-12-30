# Task C8 — Architecture Decision Record: Load Balancing & Weighted Canary Routing

## 1. Context & Problem
Cutting 100% of production traffic directly to a newly deployed application version (`v2`) risks widespread customer outages if an undetected regression slips past unit tests.

## 2. Architecture Decisions
- **Multi-AZ Application Load Balancer (`rahbar-app-alb`):** Distributes incoming HTTP/HTTPS traffic across 3 Availability Zones and monitors `/health` (`HTTP 200` every 15s) to automatically drain unhealthy backends.
- **ALB Weighted Target Groups (`90% v1-stable` / `10% v2-canary`):** Configured native Layer-7 weighted forwarding on the ALB listener so 10% of production requests hit `rahbar-tg-v2-canary` while 90% remain on `rahbar-tg-v1-stable`—enabling instant zero-downtime rollback (`100% / 0%`) if CloudWatch 5xx alarms fire.

# Task C4 — Architecture Decision Record: Automated Backups & Cross-Region DR

## 1. Context & Problem
Single-region EBS snapshots protect against accidental data corruption but cannot survive a regional outage or malicious deletion of snapshots inside the primary region.

## 2. Architecture Decisions
- **Centralized AWS Backup (`rahbar-daily-postgres-dr-plan`):** Runs daily at `02:00 UTC` (`cron(0 2 * * ? *)`), targeting all resources tagged `Workload=postgresql-primary`.
- **Cross-Region DR Replication (`ap-southeast-2` -> `ap-southeast-1`):** Automatically copies every daily encrypted snapshot into `rahbar-dr-secondary-vault` in Singapore (`ap-southeast-1`) with a 7-day lifecycle retention, achieving an RPO of 24 hours across geographic regions.
- **EBS Recycle Bin (`rahbar-ebs-recycle-bin-7d`):** Enforces a 7-day soft-delete retention window on `EBS_SNAPSHOT` resources so deleted snapshots can be recovered immediately before permanent purge.

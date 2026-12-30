# Task C3 — Architecture Decision Record: PostgreSQL Compute & `gp3` Storage

## 1. Context & Problem
Rahbar Logistics' PostgreSQL database requires predictable random IOPS for transactional order/tracking writes and high sequential throughput for nightly reconciliation queries, without over-provisioning storage capacity just to buy baseline IOPS.

## 2. Storage & Compute Decisions (`gp3` vs. `io2` & Instance Sizing)
- **`gp3` over `gp2` and `io2`:**
  - `gp2` ties IOPS to volume size (`3 IOPS/GiB`), forcing a 1 TB volume just to get 3,000 IOPS.
  - `gp3` provides **3,000 baseline IOPS** and **125–1,000 MB/s** independent of volume size at ~20% lower cost per GiB than `gp2`.
  - `io2` (Provisioned IOPS) is reserved for extreme >64,000 IOPS or sub-millisecond multi-attach workloads; for Rahbar's 3,000 IOPS / 250 MB/s target, `gp3` delivers identical performance at a fraction of the cost.
- **Instance Sizing Rationale:**
  - **Lab / Dev:** `t3.micro` / `t3.small` (burstable CPU credits, EBS-optimized by default).
  - **Production PostgreSQL:** Memory-optimized `r6i.large` (2 vCPU, 16 GiB RAM, dedicated EBS bandwidth) so hot indexes stay cached in `shared_buffers`.
- **Encryption at Rest:** KMS-encrypted (`encrypted = true`) using the regional default EBS key enforced in Task C1.

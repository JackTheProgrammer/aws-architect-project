# Rahbar Logistics — AWS Cloud Architecture & Infrastructure-as-Code Portfolio

![Terraform](https://img.shields.io/badge/Terraform-Infrastructure_as_Code-7B42BC?logo=terraform&logoColor=white)
![AWS](https://img.shields.io/badge/AWS-Cloud_Infrastructure-FF9900?logo=amazonaws&logoColor=white)
![Security](https://img.shields.io/badge/Security-IAM_%26_Cloud_Security-DC3545?logo=letsencrypt&logoColor=white)
![FinOps](https://img.shields.io/badge/FinOps-Cost_Optimization-00A86B?logo=googlecloud&logoColor=white)

A multi-track **AWS cloud architecture and Terraform portfolio** for Rahbar Logistics. The project covers workforce and workload IAM, a three-AZ dual-stack VPC, and compute, storage, backup, scaling, and load-balancing configurations. Implementations are supported by task-level automation, saved AWS CLI evidence, Terraform configuration, and design notes.

> **Scope and evidence:** This is an AWS learning and architecture project, not a claim of a fully integrated production deployment. The sections below distinguish implemented configurations and control-plane evidence from live workload behaviour that was not demonstrated.

---

## Architecture Overview

The repository contains three implementation areas. They are related design tracks, but the current Terraform does **not** deploy them as one fully integrated application stack.

```mermaid
flowchart TB
    subgraph T1["Track 1 — Identity and Access"]
        HUMAN["Workforce IAM users"]
        ROLES["Five persona roles"]
        WORKLOAD["Three workload roles and instance profiles"]
        BUCKET["Private S3 workload bucket"]
        ABAC["Squad ABAC policy"]
        HUMAN --> ROLES
        WORKLOAD --> BUCKET
        ROLES --> ABAC
    end

    subgraph T2["Track 2 — Rahbar VPC Networking"]
        VPC["rahbar-vpc-main\n10.20.0.0/16 + IPv6 /56"]
        PUB["Public subnets — 3 AZs"]
        APP["Private app subnets — 3 AZs"]
        DB["Isolated DB subnets — 3 AZs"]
        NAT["NAT Gateway"]
        EIGW["Egress-Only Internet Gateway"]
        VPCE["S3 Gateway Endpoint"]
        VPC --> PUB
        VPC --> APP
        VPC --> DB
        APP --> NAT
        APP --> EIGW
        APP --> VPCE
    end

    subgraph T3["Track 3 — Compute and Resilience Configuration"]
        DEFAULT["Default VPC data source"]
        LT["EC2 Launch Template"]
        ASG["Auto Scaling Group configuration"]
        ALB["Application Load Balancer\n90/10 weighted listener"]
        EBS["Encrypted gp3 EBS volume"]
        BACKUP["AWS Backup plan and secondary vault"]
        CW["CloudWatch game-day alarms"]
        DEFAULT --> LT
        DEFAULT --> ASG
        DEFAULT --> ALB
        EBS --> BACKUP
        ASG -.-> CW
    end

    T1 -. "separate Terraform environment" .- T2
    T2 -. "not currently integrated into the same VPC" .- T3
```

**Important topology note:** Track 2 provisions the Rahbar VPC. Track 3's compute and ALB configuration currently selects the AWS **default VPC**. The diagram therefore separates these areas instead of implying that the ASG, ALB, database volume, NAT Gateway, Egress-Only IGW, and S3 endpoint are all connected inside one deployed VPC.

---

## Project Snapshot

| Area | Implemented scope |
| --- | --- |
| AWS region | `ap-southeast-2` (Sydney) |
| Track 1 | Workforce IAM, workload identity, ABAC, access review/offboarding, IAM incident remediations |
| Track 2 | Three-AZ VPC, nine subnets, tiered routing, NAT, security groups, NACL, Flow Logs, SSM, S3 endpoint, VPC BPA, IPv6 egress |
| Track 3 | EC2 hardening defaults, launch template, gp3 EBS volume, AWS Backup, ASG, instance refresh, ALB weighted listener, CloudWatch game-day alarms |
| Infrastructure as Code | Terraform modules and separate environment root configurations |
| Verification | AWS CLI evidence, policy simulations, configuration inspection, task-specific scripts |
| Diagrams | VPC topology and resource relationships, IAM access control matrices, entire infrastructure, inter-task dependencies, flow and workflow diagrams |
| Documentation | Design decisions, deviation records, IP address plan, engineering notes, task-level README files |
| Track level design questions | To demonstrate, explain and justify the design choices made at the track level |

---

## Completed Task Scope

The task lists below describe the work completed in the repository. Tasks deliberately skipped are listed separately; they are not presented as completed.

### Track 1 — Identity and Access Management

| Task | Scope and implementation | Evidence / qualification |
| --- | --- | --- |
| **I1** | Account baseline checks, `devops-admin` MFA status, and root access-key audit. | Saved evidence records MFA active for `devops-admin`, zero root access keys, and root MFA not enabled. |
| **I2** | Nine workforce IAM users and five persona roles: CTO, Developer, Contractor, Finance, and Auditor. Role permissions and policy simulations were revised around account restrictions. | Revised permission simulation matrix: **120/120 PASS**. MFA enforcement for the persona roles and IAM Identity Center federation were not implemented. The original billing permission test was adapted after an explicit denial. |
| **I3** | Private shared S3 bucket and three workload roles / instance profiles: `notes-api`, `tasks-api`, and `nightly-reconciliation`. Policies scope S3 access to workload prefixes. | IAM policy and Access Analyzer checks were performed. Historical matrix output reported 30/30, but later diagnostics recorded Organizations-level explicit denials for the workload roles. Do not interpret the historical matrix as proof of effective live access. Live EC2 credential and prefix-isolation tests remain unproven. |
| **I5** | Squad-based ABAC using principal and resource `Squad` tags, with anti-tampering deny conditions. | **8/8 PASS** saved ABAC matrix. |
| **I7** | Contractor offboarding and reduction of broad permissions, including removal of contractor trust while retaining workload-role configuration. | Saved task evidence and policy-diff records. |
| **I8** | Six IAM incident scenarios remediated, including PassRole, ListBucket resource scope, region restrictions, KMS decrypt, service trust principal, and ExternalId. | Six incident remediation scenarios documented and tested. |

**Track 1 limitations:** I2 does not implement MFA-conditioned persona-role enforcement or IAM Identity Center. I3's later simulator diagnostics show an Organizations-level denial; the exact governing organization policy was not established by those diagnostics. Live workload credential retrieval and runtime S3 isolation were not demonstrated.

### Track 2 — VPC Networking and Perimeter Security

| Task | Scope and implementation | Evidence |
| --- | --- | --- |
| **N1** | Rahbar VPC `10.20.0.0/16`, IPv6 `/56`, and nine non-overlapping `/24` subnets across three AZs. | VPC, subnet, and gateway inspection. |
| **N2** | Separate public, private-app, and isolated-db route tables. | Route-table and subnet-association inspection. |
| **N3** | NAT Gateway and Elastic IP for private IPv4 outbound access; database subnets have no default internet route. | NAT, EIP, and route-table evidence. |
| **N4** | Security-group chain for ALB-to-app port 8080 and app-to-DB port 5432, database subnet NACL, and VPC Flow Logs. | Security-group, NACL, and Flow Logs evidence. |
| **N5** | SSM Session Manager administration, no inbound SSH rules in the inspected security groups, and an S3 Gateway VPC Endpoint. | SSM and endpoint inspection; no inbound TCP/22 rules found in the inspected groups. |
| **N6** | Account-level VPC Block Public Access set to `block-bidirectional`, with a scoped exclusion for the Rahbar VPC. | BPA and exclusion configuration evidence. |
| **N8** | Dual-stack VPC with Egress-Only Internet Gateway for private-app IPv6 outbound routing; no default IPv6 internet route on DB subnets. | IPv6 association and route-table evidence. |

N7 and N9 were skipped and are not included as completed work.

### Track 3 — Compute, Storage, Scaling, and Load Balancing

| Task | Scope and implementation | Evidence / qualification |
| --- | --- | --- |
| **C1** | Account-level EBS encryption-by-default and EC2 IMDSv2 metadata defaults. | Evidence records EBS encryption enabled with `alias/aws/ebs`, IMDSv2 required, and hop limit 1. |
| **C2** | EC2 Launch Template using a dynamically resolved Amazon Linux 2023 AMI, `t3.micro`, IMDSv2, encrypted 20 GiB gp3 root disk, and an instance profile. | Launch Template and AMI inspection. |
| **C3** | Dedicated encrypted 50 GiB gp3 EBS volume configured for 3,000 IOPS and 250 MB/s. | Volume inspection records state `available`; it was not attached to a running PostgreSQL instance in the saved evidence. |
| **C4** | Daily AWS Backup plan and seven-day EBS snapshot Recycle Bin retention. | Backup plan schedule is `cron(0 2 * * ? *)`. The configured secondary vault and copy destination are in `ap-southeast-2`; cross-region DR is not demonstrated. |
| **C5** | Mixed-instances ASG configuration, On-Demand base capacity, Spot allocation strategy, CPU target-tracking policy, and scheduled scaling configuration. | ASG evidence records min 0, max 4, desired 0. The configuration exists, but live fleet scaling and Spot interruption behaviour were not demonstrated. |
| **C7** | ASG rolling instance-refresh preferences, including 90% minimum healthy percentage, 60-second warmup, and auto rollback. | Terraform state/configuration evidence; a live rolling refresh was not demonstrated. |
| **C8** | Internet-facing ALB across three AZs, two target groups, `/health` checks, and weighted listener configuration of 90% stable / 10% canary. | Listener and target-group configuration evidence. ASG target-group attachment, healthy registered application targets, live traffic distribution, and HTTPS listener were not demonstrated. |
| **C9** | CloudWatch alarms for canary 5xx and unhealthy-target game-day scenarios. | Saved game-day evidence uses manually injected alarm states with `set-alarm-state`. It does not demonstrate automatic canary rollback or target self-healing. |

C6 was skipped and is not included as completed work.

---

## Repository Structure

The active implementation is organized around reusable modules and separate Terraform environments. Track 3's implemented resources are consolidated under `modules/compute`.

```text
aws-architect-project/
├── modules/
│   ├── iam/
│   ├── workload-identity/
│   ├── squad-abac/
│   ├── access-review/
│   ├── iam-incidents/
│   ├── networking/
│   ├── compute/
│   ├── autoscaling/          # scaffold
│   ├── load-balancing/       # scaffold
│   ├── storage/              # scaffold
│   └── backup/               # scaffold
├── environments/
│   ├── identity/
│   ├── workload-identity/
│   ├── squad-abac/
│   ├── access-review/
│   ├── iam-incidents/
│   ├── networking/
│   └── compute/
├── tasks/
│   ├── track-1-iam/
│   ├── track-2-networking/
│   └── track-3-compute/
├── evidence/
│   ├── track-1/
│   ├── track-2/
│   └── track-3/
├── diagrams/
└── docs/
```

The `autoscaling`, `load-balancing`, `storage`, and `backup` module directories are scaffolds; the implemented Track 3 Terraform is in `modules/compute`. The repository also contains task-specific design material, verification scripts, evidence, and documentation. Some general documentation files and the Track 3 master design-questions file remain empty or incomplete.

---

## Reproducibility and Verification

Terraform environments can be inspected independently. For example:

```bash
# Initialize and inspect the networking environment
terraform -chdir=environments/networking init
terraform -chdir=environments/networking validate
terraform -chdir=environments/networking plan

# Inspect the compute environment without applying changes
terraform -chdir=environments/compute init
terraform -chdir=environments/compute validate
terraform -chdir=environments/compute plan
```

Task-level scripts under `tasks/` provide build, verification, and teardown workflows where implemented. Review each task's script and variables before execution. The saved `evidence/` files are records of checks performed at the time they were collected; they are not a guarantee that resources remain deployed or that live application traffic was exercised.

**No automatic deployment is implied by this README.** Running `terraform apply` or teardown scripts can create billable resources or change existing infrastructure. Inspect the plan and account context before applying changes.

---

## Execution, validation and teardown

The repository contains task-level scripts for building, validating, and tearing down the implemented resources. The scripts are intended to work with the same project directory structure, and a cloud account that has the same permissions and service availability as the lab account used to collect the saved evidence. The scripts are not guaranteed to work in other accounts or regions.

```bash
chmod +x scripts/*.sh

# Validate without applying infrastructure changes.
./scripts/validate.sh track-1 I3
./scripts/validate.sh track-2 N4
./scripts/validate.sh track-3 C8

# Build examples: these require typed confirmation.
./scripts/build.sh track-1 I3
./scripts/build.sh track-2 N1
./scripts/build.sh track-3 C2

# Teardown examples: these require typed confirmation.
# Be particularly careful: N tasks share one environment,
# and C tasks share another.
./scripts/teardown.sh track-2 N1
./scripts/teardown.sh track-3 C2
```

---

## Security, Cost, and Operational Notes

- **IAM:** Workforce roles and workload roles are separate. The I2 persona-role MFA deviation and I3 Organizations-level denial diagnostics are documented rather than represented as solved.
- **Network access:** Track 2 uses SSM Session Manager rather than inbound SSH for the inspected environment. The S3 Gateway Endpoint is a gateway endpoint; it does not incur an hourly endpoint charge.
- **Compute topology:** Track 3 currently selects the default VPC. It is not yet integrated into the Rahbar VPC created by Track 2.
- **Backups:** The C4 secondary backup vault is in the same AWS region in the saved configuration and evidence. Do not treat it as cross-region disaster recovery.
- **Cost hygiene:** Task teardown scripts are provided where implemented. NAT Gateways, public IPv4 addresses, load balancers, and EBS volumes can incur charges while provisioned. Verify cleanup and current AWS pricing rather than assuming the lab has zero idle cost.
- **Account restrictions:** Some IAM and regional operations were adapted around AWS Organizations restrictions. A denial should not be attributed to a specific SCP unless the relevant policy evaluation establishes that cause.

---

## Skipped Tasks and Scope

The following tasks were intentionally not completed and are not claimed as deliverables:

- **Track 1:** I4
- **Track 2:** N7, N9
- **Track 3:** C6
- **Capstone:** X1 is outside this README's scope.

---

## Documentation

- [Track 1 I2 design decisions](./docs/track-1-I2-design-decisions.md)
- [Track 1 I2 deviation record](./docs/track-1-I2-deviation-record.md)
- [IP address plan](./docs/ip-address-plan.md)
- [Engineering notes](./dev-notes.md)

Other files under `docs/` provide locations for additional project documentation; check their contents before treating them as completed design documents.

---

## License and Project Context

This repository documents an AWS learning and architecture project for Rahbar Logistics. Resource identifiers and evidence reflect a particular lab account and collection period. They should not be treated as reusable production defaults. Before production adoption, address the documented IAM, workload integration, backup, HTTPS, and operational validation gaps.

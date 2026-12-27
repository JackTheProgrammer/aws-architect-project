# I3 — Workload Identity Design

## Problem

Three EC2 workloads share one S3 bucket. Each workload must access only
the prefixes required for its business function. Static credentials must
not be stored on servers or in source repositories.

## Workload access requirements

| Workload | Read | Write |
|---|---|---|
| notes-api | photos/ | photos/ |
| tasks-api | pod/ | pod/ |
| nightly-reconciliation | photos/, pod/ | reports/ |

## Options considered

### Option A — Shared IAM user and access keys

All workloads use a shared IAM user with long-lived access keys.

Rejected because credentials are difficult to rotate, attribution is weak,
and compromise of one workload exposes credentials used by the others.

### Option B — Separate EC2 IAM roles and instance profiles

Each workload receives a dedicated IAM role through its EC2 instance profile.
AWS STS supplies temporary credentials through EC2 instance metadata.

Selected because credentials are temporary, automatically rotated by AWS,
and each workload has an independently scoped permission policy.

## Selected architecture

- One dedicated private S3 bucket.
- Three workload-specific IAM roles.
- Three EC2 instance profiles.
- EC2 service principal trust on each role.
- Prefix-scoped ListBucket, GetObject, and PutObject permissions.
- No IAM user access keys.
- IAM Access Analyzer policy validation before deployment.

## Security boundaries

- notes-api: photos/ only.
- tasks-api: pod/ only.
- nightly-reconciliation: read photos/ and pod/; write reports/.
- No s3:ListAllMyBuckets permission.
- No unqualified bucket listing permission.
- No object delete permission.
- No access to other workloads' object prefixes.

## Trade-offs

Separate roles and policies create more IAM resources than a shared role,
but provide workload isolation, clearer audit attribution, and smaller
credential-compromise blast radius.

The design assumes EC2 workloads. If the workloads move to ECS, EKS, or
Lambda, their corresponding task, pod, or execution roles should replace
EC2 instance profiles.

## Deployment scope

This environment is isolated from the existing I2 Terraform state.
It creates a dedicated I3 bucket rather than modifying the previous
storage-design lab bucket.

## Verification limitation

IAM policy simulation verifies authorization decisions. It does not by
itself prove that an actual EC2 instance retrieved credentials from IMDSv2.
That final acceptance test requires the relevant workload instances to
have these instance profiles attached and to execute tests using their
instance metadata credentials.

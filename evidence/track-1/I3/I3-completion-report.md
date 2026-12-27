# I3 Completion Report

## Implemented

- Dedicated shared S3 bucket.
- Public access blocked.
- Default AES256 encryption.
- Bucket versioning enabled.
- Three EC2-trusted workload IAM roles.
- Three EC2 instance profiles.
- Prefix-scoped S3 policies.
- IAM Access Analyzer validation.
- IAM policy simulation matrix.
- Terraform state and resource evidence.
- Design documentation and architecture diagram.

## Permission boundaries

| Workload | Read | Write |
|---|---|---|
| notes-api | photos/ | photos/ |
| tasks-api | pod/ | pod/ |
| nightly-reconciliation | photos/, pod/ | reports/ |

## Acceptance evidence interpretation

The policy matrix tests allowed and denied actions across all three prefixes
and checks that workloads cannot enumerate all buckets.

IAM Access Analyzer checks policy findings for errors and security warnings.

The following live-instance acceptance criteria remain pending until the
actual workload EC2 instances are attached to these profiles and tested:

- Prove credentials are retrieved from EC2 instance metadata.
- Capture temporary credential expiration timestamps.
- Verify a workload cannot read another workload's prefix using its actual
  instance metadata credentials.
- Inspect each workload server for absence of static credential files.

Policy simulation is not represented as a substitute for those live tests.

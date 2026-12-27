# Workload Identity Module — I3

Creates one dedicated private S3 bucket and three EC2 workload identities.

| Workload | Read | Write |
|---|---|---|
| notes-api | photos/ | photos/ |
| tasks-api | pod/ | pod/ |
| nightly-reconciliation | photos/, pod/ | reports/ |

Each workload receives a dedicated EC2-trusted IAM role and instance profile.
No IAM user access keys are created.

The bucket has public access blocked, AES256 default encryption, and versioning.

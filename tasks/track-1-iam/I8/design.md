# Task I8 — Live Access Incidents: Root-Cause & Fix Playbook

| # | Symptom | Root Cause | Fix Applied |
|---|---|---|---|
| **1** | `ec2:RunInstances` with instance profile fails | Caller lacks `iam:PassRole` on the target workload role | Added `iam:PassRole` scoped to `Rahbar-I3-*` with `iam:PassedToService = amazonaws.com` |
| **2** | App reads S3 objects by key, fails listing folder | `s3:GetObject` was on `bucket/prefix/*`, missing `s3:ListBucket` on `bucket` ARN | Added `s3:ListBucket` on bucket ARN with `StringLike` `s3:prefix` condition |
| **3** | IAM/STS CLI commands fail under region lock | IAM is a global control plane (`us-east-1`); blanket `Deny` blocked non-regional calls | Exempted global services (`iam:*`, `sts:*`, `budgets:*`, `ce:*`) via `NotAction` |
| **4** | Reading SSE-KMS encrypted S3 report fails | Role had `s3:GetObject` but lacked `kms:Decrypt` on the CMK | Granted `kms:Decrypt` / `kms:GenerateDataKey` conditioned on `kms:ViaService = s3.*.amazonaws.com` |
| **5** | Lambda function cannot assume execution role | Role trust policy listed `amazonaws.com` instead of `amazonaws.com` | Updated `AssumeRolePolicyDocument` principal to `amazonaws.com` |
| **6** | Cross-account partner role vulnerable / rejected | Missing `sts:ExternalId` condition in role trust policy | Added `StringEquals` condition enforcing vendor `sts:ExternalId` |

# Task I7 — Architecture Decision Record: Offboarding & Access Review

## 1. Context & Problem
Over time, IAM permissions accumulate ("permission creep") and departing contractors leave behind active credentials or role trust entries. Rahbar Logistics requires a repeatable access review process, least-privilege policy tightening, and a zero-downtime contractor offboarding runbook.

## 2. Architecture Decisions & Actions
1. **IAM Credential Report Audit:** Generated and parsed `iam-credential-report.csv` to identify console password usage, access key age, and MFA compliance across all identities.
2. **Least-Privilege Policy Shrinking:** Replaced broad `s3:*` and `ec2:*` wildcards with `Rahbar-I7-Shrunk-Reporting-LeastPrivilege`, scoping actions strictly to `ec2:DescribeInstances`, `s3:ListBucket` (`reports/*`), and `s3:GetObject` (`reports/*`). Documented via unified diff (`policy-shrink-diff.patch`).
3. **Zero-Downtime Contractor Offboarding:**
   - Removed console login profile and deactivated/deleted any access keys for `rahbar-contractor-01`.
   - Updated `Rahbar-Contractor-Role` trust policy to explicitly deny `sts:AssumeRole`.
   - Tagged `rahbar-contractor-01` with `Status=Offboarded`.
   - **Workload Continuity Preserved:** Left `Rahbar-I3-notes-api-Role`, `Rahbar-I3-tasks-api-Role`, and `Rahbar-I3-nightly-reconciliation-Role` untouched because workloads authenticate via EC2 Instance Profiles rather than human contractor credentials.

## 3. Repeatable Offboarding Runbook
1. Generate IAM Credential Report and review active keys/sessions.
2. Delete console login profile (`aws iam delete-login-profile`).
3. Deactivate and delete all IAM access keys (`update-access-key` -> `delete-access-key`).
4. Revoke `sts:AssumeRole` trust on human persona roles (never delete service/workload roles).
5. Verify workload roles remain active and serving production traffic.

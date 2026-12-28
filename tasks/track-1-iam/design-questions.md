# Track 1 — Master IAM & Access Design Questions

## 1. Why separate human identities (I2) from workload identities (I3)?
Human staff authenticate interactively (with MFA and short-lived `sts:AssumeRole` sessions) and require RBAC/ABAC boundaries (`Env=prod` protections, `Squad` isolation). Compute workloads (`notes-api`, `tasks-api`, `reconciliation`) run unattended on EC2 and authenticate automatically via Instance Profiles and IMDSv2 temporary credentials, eliminating static `.env` access keys.

## 2. Why is `s3:ListBucket` separated from `s3:GetObject` / `s3:PutObject`?
`s3:ListBucket` operates on the **bucket** resource (`arn:aws:s3:::bucket-name`) and uses the `s3:prefix` condition key, whereas `s3:GetObject` and `s3:PutObject` operate on **object** resources (`arn:aws:s3:::bucket-name/prefix/*`). Separating them prevents a workload from enumerating unauthorized folders while still allowing prefix-scoped listing.

## 3. How does ABAC (I5) improve scalability over pure RBAC (I2)?
In RBAC, adding a new engineering squad requires cloning roles and policies. With ABAC, a single IAM policy compares `${aws:PrincipalTag/Squad}` against `${aws:ResourceTag/Squad}`, allowing new squads or developers to be onboarded purely by setting user/resource tags—backed by an explicit `Deny` preventing users from modifying `Squad` tags.

## 4. How does offboarding (I7) guarantee zero downtime for running workloads?
Human contractors assume dedicated human roles (`Rahbar-Contractor-Role`), whereas running applications assume independent service roles (`Rahbar-I3-*-Role`) via EC2 Instance Profiles. Revoking `rahbar-contractor-01` keys, login profile, and `AssumeRole` trust immediately cuts off human access while leaving workload credentials uninterrupted.

## 5. How were AWS Free Plan SCP (`p-1ok9f07m`) boundaries handled cleanly?
Diagnostic policy simulations (`simulate-principal-policy`) confirmed that the upstream AWS Free Plan SCP restricts `iam:CreateGroup`, `access-analyzer:*`, and legacy `aws-portal:*` calls while permitting `iam:CreateRole`, `iam:CreatePolicy`, `s3:*`, and `ec2:*` in `ap-southeast-2`. Adapting RBAC from IAM Groups to MFA-conditioned IAM Roles (`sts:AssumeRole`) preserved 100% of least-privilege isolation without requiring management-account SCP edits.

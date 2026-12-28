# I5 — ABAC Design Questions

1. **Why ABAC over RBAC for squad isolation?**
   RBAC requires cloning policies/roles per squad (`TrackingDevPolicy`, `PickupsDevPolicy`). ABAC uses one single policy comparing `aws:PrincipalTag/Squad` to `aws:ResourceTag/Squad`, scaling to dozens of squads without policy sprawl.
2. **How do we prevent a developer from hijacking another squad's server?**
   An explicit `Deny` statement blocks `iam:TagUser`, `iam:UntagUser`, `ec2:CreateTags`, and `ec2:DeleteTags` when `aws:TagKeys` contains `Squad` or `Env`.

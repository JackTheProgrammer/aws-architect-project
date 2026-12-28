# Squad Self-Service ABAC Module — I5

Implements Attribute-Based Access Control (ABAC) using a single shared IAM policy
comparing `aws:PrincipalTag/Squad` against `aws:ResourceTag/Squad` and `aws:RequestTag/Squad`.

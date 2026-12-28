# Task I5 — Architecture Decision Record: Squad Self-Service (ABAC)

## 1. Context & Problem
Rahbar Logistics splits its 4 developers into two autonomous squads (`tracking` and `pickups`). Creating separate IAM policies per squad does not scale when adding new engineers or reassigning developers across squads.

## 2. Architecture Decision
- **Attribute-Based Access Control (ABAC):** Tagged `rahbar-dev-01` and `rahbar-dev-02` with `Squad=tracking`, and `rahbar-dev-03` and `rahbar-dev-04` with `Squad=pickups`.
- **Single Shared Policy (`Rahbar-I5-Squad-ABAC-SelfService`):** Uses dynamic policy variables (`${aws:PrincipalTag/Squad}`) matched against `aws:RequestTag/Squad` on `ec2:RunInstances` and `aws:ResourceTag/Squad` on `ec2:StartInstances`, `StopInstances`, `RebootInstances`, and `TerminateInstances`.
- **Tag-Tampering Guardrail:** Explicit `Deny` on `iam:TagUser`, `iam:UntagUser`, `ec2:CreateTags`, and `ec2:DeleteTags` whenever `aws:TagKeys` includes `Squad` or `Env`, preventing lateral privilege escalation across squads.

## 3. Operational Scalability
Onboarding a 5th developer or moving an engineer between squads requires updating only their IAM user `Squad` tag—zero IAM policy edits required.

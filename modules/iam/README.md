
# IAM Module

Reusable Terraform module for managing Rahbar Logistics IAM identities, roles, and permissions.

## Responsibilities

- Create IAM roles with configurable trust policies.
- Create and manage IAM users.
- Create reusable customer-managed IAM policies.
- Attach customer-managed policies to IAM roles.
- Attach selected customer-managed policies directly to IAM users.
- Attach AWS-managed policies to IAM roles.

## Security Principles

- Human identities are represented by individual IAM users.
- Job-based permissions are assigned through IAM roles.
- Role trust policies restrict access to explicitly assigned IAM users.
- MFA is required when assuming Rahbar IAM roles.
- MFA guardrail policies restrict role-session operations.
- MFA self-service permissions are attached directly to IAM users.
- Access keys and console login profiles are not created by this module.
- Existing administrative identities are not managed by this module.
- Workload identities and cross-account vendor roles are handled separately.

## Role Architecture

The module supports the following Rahbar roles:

| IAM Role | Responsibility |
| --- | --- |
| Rahbar-CTO-Role | Administrative access |
| Rahbar-Developer-Role | Development and staging EC2 management |
| Rahbar-Contractor-Role | Restricted EC2 management |
| Rahbar-Finance-Role | Billing and cost visibility |
| Rahbar-Auditor-Role | Security and S3 configuration auditing |

## Policy Management

Customer-managed policies are created independently and attached according to their intended purpose.

| Policy | Attachment |
| --- | --- |
| mfa_guardrail | All five IAM roles |
| mfa_self_service | All nine IAM users |
| developer_ec2 | Developer and Contractor roles |
| finance_billing | Finance role |
| auditor_s3 | Auditor role |

AWS-managed policies are also supported through the module:

- AdministratorAccess
- Billing
- SecurityAudit

## Terraform Resources

| Resource | Purpose |
| --- | --- |
| aws_iam_role | Creates IAM roles |
| aws_iam_user | Creates IAM users |
| aws_iam_policy | Creates customer-managed policies |
| aws_iam_role_policy_attachment | Attaches policies to roles |
| aws_iam_user_policy_attachment | Attaches policies to users |

## Module Inputs

- `name_prefix`
- `roles`
- `users`
- `policies`
- `managed_policy_attachments`

## Module Outputs

- `role_names`
- `role_arns`
- `user_names`
- `user_arns`
- `custom_policy_arns`

## Important Implementation Note

The original group-based design was adapted to use IAM roles because the current AWS Organizations policy evaluation explicitly denies the required IAM group-management operations.

This is an implementation adaptation, not a claim that the original group-based requirement has been fulfilled.

Initial user authentication, credential provisioning, and MFA enrolment must be handled through a separate secure bootstrap process. This module deliberately does not manage IAM access keys or console passwords.

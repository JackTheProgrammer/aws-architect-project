# I2 - An Access Model for the People

## 1. How are identities organised, and why does this structure work at 100 staff?

The lab uses individual IAM identities for the nine Rahbar users, with permissions
provided through five IAM roles:

| Persona | IAM role | Users |
| --- | --- | --- |
| CTO | Rahbar-CTO-Role | rahbar-cto-01 |
| Developer | Rahbar-Developer-Role | rahbar-dev-01 to rahbar-dev-04 |
| Contractor | Rahbar-Contractor-Role | rahbar-contractor-01 |
| Finance | Rahbar-Finance-Role | rahbar-finance-01 |
| Auditor | Rahbar-Auditor-Role | rahbar-auditor-01 and rahbar-auditor-02 |

No permissions are attached directly to the Rahbar IAM users. The users assume
their assigned roles, and the role policies determine their permissions.

IAM group creation and group-policy attachment were denied in this lab account.
Therefore, role-based access was used as the working implementation.

For an organisation of 100 staff, individual user-to-role trust relationships
would not be the preferred long-term approach. Rahbar should use centrally
managed workforce identities and group-based role assignments through IAM
Identity Center. Staff changes would then be managed through directory groups
and permission sets rather than individual IAM policy changes.

## 2. What should Rahbar use for sign-in across several accounts and a company directory?

The target architecture is AWS IAM Identity Center integrated with the company's
central identity provider.

The company directory should manage employee identities and group membership.
IAM Identity Center should map those groups to permission sets and AWS accounts.
MFA should be enforced through the organisation's identity provider or the
central workforce authentication policy.

This provides central provisioning, single sign-on, consistent permissions,
and simpler employee onboarding and offboarding.

This integration was not deployed in the current lab. The lab operates from a
constrained member/builder account and does not have the required management
account or delegated Identity Center administration access to build and manage
the organisation-wide workforce integration.

This is an account and organisation administration limitation in this lab,
not a claim that every AWS Free Tier account is universally prohibited from
using IAM Identity Center.

## 3. How is auditor access restricted to configuration rather than customer data?

The auditor role has the AWS managed SecurityAudit policy and a custom S3
configuration-read policy.

The custom policy permits bucket listing and selected bucket configuration
operations, such as reading bucket policies, encryption, versioning, lifecycle
configuration, and public-access-block settings.

The custom policy does not grant s3:GetObject. The permission simulator tests
bucket listing, configuration reads, and object retrieval separately.

## 4. How is finance access restricted?

The finance role has a dedicated billing and cost policy. It permits the
specified billing, Cost Explorer, and Budgets read operations.

It does not grant EC2 instance-listing or management permissions. The permission
matrix tests billing and budget actions against EC2 actions.

## 5. How are developer production restrictions implemented?

The developer role can inspect EC2 configuration and manage instances tagged
Env=dev or Env=staging.

The policy explicitly denies the selected EC2 modification actions when the
instance is tagged Env=prod. The matrix tests the same actions against dev,
staging, and prod resource-tag contexts.

## 6. MFA implementation status

MFA enforcement was deliberately omitted from this lab implementation.

The original requirement is that console and CLI access must require MFA, and
that a user with only long-term access keys and no MFA-authenticated session
must be denied. This acceptance criterion is NOT MET.

Nine separate user-device enrollment and activation workflows would require
individual authenticator setup and TOTP-based activation. Terraform can
provision virtual MFA device resources, but it cannot independently enroll
each person's authenticator or produce the user's activation codes.

This is recorded as a lab implementation and time constraint. AWS Free Tier
does not universally disable MFA; MFA remains a required production control
and must be implemented before this design is used for real workforce access.

## 7. Testing scope and limitations

The permission matrix uses IAM policy simulation against each persona role.
It tests role policy decisions, including resource-tag conditions. It does not
represent a live console login or a real assumed-role session for every user.

The role trust policies and user-to-role assignments must also be reviewed.
The simulator results must not be presented as proof that actual user login,
MFA enforcement, or Identity Center federation has been completed.

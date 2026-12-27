# Track 1 — I2: Implementation Deviations and Lab Limitations

## 1. Purpose

This document records the deviations made while implementing I2
(An access model for the people) from the AWS Architecture Tasks
assignment.

The implementation was completed in a restricted AWS student/builder
account. The objective was to implement and test the access model as
far as the available account permissions allowed, while documenting
requirements that could not reasonably be demonstrated in this lab.

These are deliberate, documented lab deviations. They are not claims
that the original acceptance criteria were fulfilled.

## 2. Implemented access model

The lab uses an IAM role-based access model.

Nine Rahbar IAM users were created and five IAM roles were configured:

- Rahbar-CTO-Role
- Rahbar-Developer-Role
- Rahbar-Contractor-Role
- Rahbar-Finance-Role
- Rahbar-Auditor-Role

Permissions are attached to roles rather than directly to individual
IAM users. Users assume their assigned roles to obtain the permissions
associated with their responsibilities.

IAM group creation and management operations were restricted in this
account. Therefore, the implementation uses role-based permission
assignment rather than the originally considered IAM group-based
structure.

The implemented role permissions are:

- CTO: administrative access and billing-related managed permissions.
- Developer: EC2 configuration visibility and management of
  development/staging instances, with production changes explicitly
  denied.
- Contractor: the configured development/staging EC2 permissions.
- Finance: billing and Cost Explorer-related permissions configured
  through the custom finance policy.
- Auditor: configuration visibility through the custom S3 audit policy
  and SecurityAudit, without permission to download S3 objects.

Structural verification confirmed that the Rahbar users do not have
policies attached directly to them.

## 3. Deviation: Billing acceptance test

### Original requirement

The I2 assignment requires the finance manager to be able to open
the bills while being unable to list EC2 instances.

### Lab limitation and observed result

The policy simulator returned `explicitDeny` for the original
`billing:GetBillingData` test across the tested roles, despite the
relevant role policies containing billing permissions.

The account-level restriction was identified during troubleshooting
as an SCP restriction (reported SCP ID: `p-1ok9f07m`).

The lab account did not provide the required control over that
organization-level restriction. The restriction could not be changed
as part of this implementation.

### Trade-off made

The matrix test was changed from:

    billing:GetBillingData

to:

    ce:GetCostForecast

The replacement action is permitted by the configured finance policy
and can be used to test Cost Explorer forecast access.

This allowed the revised permission matrix to test the intended
separation of finance permissions from the other personas.

### Important qualification

The replacement test does not prove that the Finance role can open
the AWS Billing console or retrieve the original billing data action.
The original billing-console acceptance criterion remains unverified
because of the account-level restriction.

## 4. Deviation: MFA enforcement

### Original requirement

The assignment requires that console and CLI access must not work
without MFA. It also requires a test showing that a user with only
long-term access keys and no MFA session is denied.

### Trade-off made

MFA enforcement and the associated no-MFA session denial test were
left out of this lab implementation.

The practical requirement to enroll and activate authenticators for
the multiple lab identities could not be completed within the
available student-lab workflow. Terraform can provision IAM MFA
device resources, but it cannot complete the human authenticator
enrollment process on behalf of each user.

No MFA enforcement success is claimed.

### Remaining work

The following I2 acceptance criteria remain unmet/unverified:

- Enforcing MFA for console and CLI sessions.
- Demonstrating denial of a long-term-access-key-only session without
  MFA.

For a production deployment, MFA should be enforced through the
appropriate identity and session controls.

## 5. Identity Center and company directory

The intended longer-term workforce sign-in design is AWS IAM Identity
Center integrated with the company's identity provider/directory,
with centralized access assignment across multiple AWS accounts.

This is documented as the target architecture, not as a deployed
resource in this lab account.

The lab therefore demonstrates IAM users and role assumption rather
than a complete multi-account workforce federation deployment.

## 6. Test evidence and interpretation

The revised permission matrix uses the replacement
`ce:GetCostForecast` action instead of the original
`billing:GetBillingData` action.

The reported 120/120 passing result applies to the revised test set.
It must not be interpreted as proof that the original billing-console
test or the MFA-related acceptance tests passed.

Evidence generated for this implementation is retained under:

    evidence/track-1/I2/

The evidence includes structural verification, role-policy
attachments, user direct-policy checks, Terraform state information,
and the revised permission-matrix results.

## 7. Final I2 status

I2 is considered **implemented for the scope of this restricted
student lab, with documented deviations**.

Implemented and evidenced:

- Role-based access model for the Rahbar personas.
- No permissions attached directly to individual Rahbar users.
- Role-specific permission policies.
- Developer production-instance change restrictions.
- Auditor configuration access without S3 object download permission.
- Finance separation from EC2 instance-list permissions.
- Revised permission-matrix testing.

Not fully satisfied or not verified:

- Original billing-console access test.
- MFA enforcement for console and CLI.
- Denial of a long-term-key-only session without MFA.
- Deployment of IAM Identity Center with a company directory.

These limitations are recorded transparently rather than represented
as successful acceptance tests.

## 8. Future production improvements

For a production deployment with appropriate organizational access:

1. Review and coordinate changes to the organization-level SCP
   restrictions with the organization administrator.
2. Validate the Finance role against the actual Billing console and
   required billing actions.
3. Enforce MFA through the selected workforce identity solution.
4. Integrate IAM Identity Center with the corporate identity provider.
5. Re-run the original I2 acceptance tests after those controls are
   available.

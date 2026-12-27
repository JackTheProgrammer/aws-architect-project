# I3 — Temporary Credentials and Instance Profile Evidence

## Credential delivery design

Each workload has its own EC2 instance profile:

- Rahbar-I3-notes-api-Profile
- Rahbar-I3-tasks-api-Profile
- Rahbar-I3-nightly-reconciliation-Profile

Each profile contains its corresponding workload IAM role. The role trust
policy allows the EC2 service principal to assume it.

When attached to an EC2 instance, the instance profile allows EC2 to obtain
temporary STS role credentials and expose them through instance metadata.

Applications should use the AWS SDK default credential provider chain.
They must not store access keys in files, environment files, container
images, or source repositories.

## Expiration

The EC2 metadata credential response includes an Expiration timestamp.
The AWS SDK refreshes credentials as required. The expiration value must
be captured from a running workload instance to provide live evidence.

## Evidence status

Terraform proves the roles and instance profiles exist and are associated.
It does not prove that a running workload instance retrieved credentials.

A live test still requires each actual workload EC2 instance to have its
matching instance profile attached, followed by a metadata credential test.

No static IAM user access keys were created by this implementation.

# I3 — Design Questions and Answers

## Why not use IAM users and access keys?

Long-lived access keys on EC2 instances create persistent secrets that
can leak through files, images, logs, or repositories. EC2 instance
profiles provide temporary STS credentials without distributing keys.

## Why separate roles?

Each workload has a distinct permission boundary. A compromise of notes-api
must not grant access to pod/ or reports/.

## How are credentials delivered?

EC2 assumes the role associated with its instance profile. The EC2
instance metadata service exposes temporary credentials to the instance.
Applications use the AWS SDK credential provider chain.

## How do credentials expire?

EC2 role credentials are temporary STS credentials with an expiration
timestamp. The SDK refreshes them through the instance metadata provider.
The application should not copy or persist them.

## Why restrict ListBucket separately?

S3 object permissions and bucket listing permissions are separate.
ListBucket is scoped to allowed prefixes using the s3:prefix condition.

## Why no ListAllMyBuckets?

The workloads do not need to enumerate every bucket in the AWS account.
They already know the bucket name from application configuration.

## How are policies validated?

AWS IAM Access Analyzer validate-policy checks each deployed identity
policy for errors and security warnings before the permission test results
are accepted.

## What is not proven by policy simulation?

Simulation does not prove actual instance metadata credential delivery,
credential expiration on a running EC2 instance, or application behavior.
Those require a live workload instance test.

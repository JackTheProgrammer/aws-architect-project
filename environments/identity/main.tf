
locals {
  # ------------------------------------------------------------
  # Rahbar IAM users
  # ------------------------------------------------------------

  users = {
    rahbar-cto-01 = {
      role_name = "Rahbar-CTO-Role"
    }

    rahbar-dev-01 = {
      role_name = "Rahbar-Developer-Role"
    }

    rahbar-dev-02 = {
      role_name = "Rahbar-Developer-Role"
    }

    rahbar-dev-03 = {
      role_name = "Rahbar-Developer-Role"
    }

    rahbar-dev-04 = {
      role_name = "Rahbar-Developer-Role"
    }

    rahbar-contractor-01 = {
      role_name = "Rahbar-Contractor-Role"
    }

    rahbar-finance-01 = {
      role_name = "Rahbar-Finance-Role"
    }

    rahbar-auditor-01 = {
      role_name = "Rahbar-Auditor-Role"
    }

    rahbar-auditor-02 = {
      role_name = "Rahbar-Auditor-Role"
    }
  }

  common_tags = {
    Project = "bootcamp"
    Owner   = var.owner
    Env     = "lab"
  }

  # ------------------------------------------------------------
  # IAM role definitions
  # ------------------------------------------------------------

  role_definitions = {
    Rahbar-CTO-Role = {
      description = "Administrative role for Rahbar CTO."
    }

    Rahbar-Developer-Role = {
      description = "Development and staging EC2 management role."
    }

    Rahbar-Contractor-Role = {
      description = "Restricted development and staging EC2 role."
    }

    Rahbar-Finance-Role = {
      description = "Read-only billing and budget access role."
    }

    Rahbar-Auditor-Role = {
      description = "Read-only audit role without S3 object downloads."
    }
  }

  # ------------------------------------------------------------
  # IAM role trust policies
  #
  # Each role trusts only its assigned IAM users.
  # MFA enforcement has intentionally been omitted.
  # ------------------------------------------------------------

  roles = {
    for role_name, definition in local.role_definitions :
    role_name => {
      description = definition.description

      trust_policy = jsonencode({
        Version = "2012-10-17"

        Statement = [
          {
            Effect = "Allow"

            Principal = {
              AWS = [
                for username, user in local.users :
                "arn:aws:iam::${data.aws_caller_identity.current.account_id}:user/${username}"
                if user.role_name == role_name
              ]
            }

            Action = "sts:AssumeRole"
          }
        ]
      })

      tags = merge(local.common_tags, {
        Role = role_name
      })
    }
  }

  # ------------------------------------------------------------
  # Developer and contractor EC2 permissions
  # ------------------------------------------------------------

  developer_ec2_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "ReadEC2Configuration"
        Effect = "Allow"

        Action = [
          "ec2:Describe*"
        ]

        Resource = "*"
      },
      {
        Sid    = "ManageDevelopmentAndStagingInstances"
        Effect = "Allow"

        Action = [
          "ec2:StartInstances",
          "ec2:StopInstances",
          "ec2:RebootInstances",
          "ec2:TerminateInstances",
          "ec2:ModifyInstanceAttribute",
          "ec2:CreateTags",
          "ec2:DeleteTags"
        ]

        Resource = "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}:instance/*"

        Condition = {
          StringEquals = {
            "ec2:ResourceTag/Env" = [
              "dev",
              "staging"
            ]
          }
        }
      },
      {
        Sid    = "ExplicitlyDenyProductionChanges"
        Effect = "Deny"

        Action = [
          "ec2:StartInstances",
          "ec2:StopInstances",
          "ec2:RebootInstances",
          "ec2:TerminateInstances",
          "ec2:ModifyInstanceAttribute",
          "ec2:CreateTags",
          "ec2:DeleteTags"
        ]

        Resource = "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}:instance/*"

        Condition = {
          StringEquals = {
            "ec2:ResourceTag/Env" = "prod"
          }
        }
      }
    ]
  })

  # ------------------------------------------------------------
  # Finance billing permissions
  # ------------------------------------------------------------

  finance_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "ReadBillingAndCostInformation"
        Effect = "Allow"

        Action = [
          "aws-portal:ViewBilling",
          "aws-portal:ViewUsage",
          "aws-portal:ViewPaymentMethods",
          "billing:Get*",
          "billing:List*",
          "budgets:ViewBudget",
          "budgets:Describe*",
          "ce:GetCostAndUsage",
          "ce:GetCostForecast",
          "ce:GetDimensionValues",
          "ce:GetTags",
          "cur:DescribeReportDefinitions"
        ]

        Resource = "*"
      }
    ]
  })

  # ------------------------------------------------------------
  # Auditor S3 permissions
  #
  # Bucket listing and configuration inspection only.
  # No s3:GetObject permission.
  # ------------------------------------------------------------

  auditor_s3_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "ListAndInspectS3Buckets"
        Effect = "Allow"

        Action = [
          "s3:ListAllMyBuckets",
          "s3:GetBucketLocation",
          "s3:GetBucketAcl",
          "s3:GetBucketPolicy",
          "s3:GetBucketPolicyStatus",
          "s3:GetBucketTagging",
          "s3:GetBucketVersioning",
          "s3:GetEncryptionConfiguration",
          "s3:GetLifecycleConfiguration",
          "s3:GetReplicationConfiguration",
          "s3:GetBucketLogging",
          "s3:GetBucketWebsite",
          "s3:GetBucketNotification",
          "s3:GetPublicAccessBlock",
          "s3:GetAccountPublicAccessBlock"
        ]

        Resource = "*"
      }
    ]
  })

  # ------------------------------------------------------------
  # Customer-managed policy assignments
  # ------------------------------------------------------------

  role_policies = {
    developer_ec2 = {
      description = "Allow development and staging EC2 management only."
      policy_json = local.developer_ec2_policy

      role_names = [
        "Rahbar-Developer-Role",
        "Rahbar-Contractor-Role"
      ]
    }

    finance_billing = {
      description = "Read-only billing and budget access."
      policy_json = local.finance_policy

      role_names = [
        "Rahbar-Finance-Role"
      ]
    }

    auditor_s3 = {
      description = "Bucket configuration access without object downloads."
      policy_json = local.auditor_s3_policy

      role_names = [
        "Rahbar-Auditor-Role"
      ]
    }
  }

  # ------------------------------------------------------------
  # AWS-managed policy assignments
  # ------------------------------------------------------------

  managed_policy_attachments = {
    cto_administrator = {
      role_name  = "Rahbar-CTO-Role"
      policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
    }

    cto_billing = {
      role_name  = "Rahbar-CTO-Role"
      policy_arn = "arn:aws:iam::aws:policy/job-function/Billing"
    }

    auditor_security_audit = {
      role_name  = "Rahbar-Auditor-Role"
      policy_arn = "arn:aws:iam::aws:policy/SecurityAudit"
    }
  }
}

# --------------------------------------------------------------
# IAM module
# --------------------------------------------------------------

module "iam" {
  source = "../../modules/iam"

  name_prefix = "Rahbar-I2"

  roles = local.roles

  users = {
    for username, user in local.users :
    username => {
      role_name = user.role_name

      tags = merge(local.common_tags, {
        Role = user.role_name
      })
    }
  }

  policies = local.role_policies

  managed_policy_attachments = local.managed_policy_attachments
}

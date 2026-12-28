data "aws_caller_identity" "current" {}

# 1. Tag the 4 existing Rahbar developers with their Squad attribute (managed in I2 state)
resource "terraform_data" "developer_squad" {
  for_each = var.developer_squads

  input = {
    user_name = each.key
    squad     = each.value
  }

  provisioner "local-exec" {
    command = "aws iam tag-user --user-name ${each.key} --tags Key=Squad,Value=${each.value}"
  }

  provisioner "local-exec" {
    when    = destroy
    command = "aws iam untag-user --user-name ${self.input.user_name} --tag-keys Squad || true"
  }
}

# 2. Single Shared ABAC Policy (Governs both Tracking & Pickups squads with zero per-squad duplication)
resource "aws_iam_policy" "squad_abac" {
  name        = "Rahbar-I5-Squad-ABAC-SelfService"
  description = "Attribute-Based Access Control allowing developers to manage only EC2 resources matching their Squad principal tag."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AllowReadOnlyDiscovery"
        Effect   = "Allow"
        Action   = [
          "ec2:DescribeInstances",
          "ec2:DescribeTags",
          "ec2:DescribeSecurityGroups",
          "ec2:DescribeSubnets",
          "ec2:DescribeVpcs"
        ]
        Resource = "*"
      },
      {
        Sid      = "AllowRunInstancesWithMatchingSquadTag"
        Effect   = "Allow"
        Action   = ["ec2:RunInstances"]
        Resource = "arn:aws:ec2:*:*:instance/*"
        Condition = {
          StringEquals = {
            "aws:RequestTag/Squad" = "$${aws:PrincipalTag/Squad}"
          }
        }
      },
      {
        Sid      = "AllowTaggingNewInstancesWithMatchingSquad"
        Effect   = "Allow"
        Action   = ["ec2:CreateTags"]
        Resource = "arn:aws:ec2:*:*:instance/*"
        Condition = {
          StringEquals = {
            "ec2:CreateAction"     = "RunInstances"
            "aws:RequestTag/Squad" = "$${aws:PrincipalTag/Squad}"
          }
        }
      },
      {
        Sid      = "AllowRunInstancesDependencies"
        Effect   = "Allow"
        Action   = ["ec2:RunInstances"]
        Resource = [
          "arn:aws:ec2:*:*:subnet/*",
          "arn:aws:ec2:*:*:network-interface/*",
          "arn:aws:ec2:*:*:volume/*",
          "arn:aws:ec2:*:*:key-pair/*",
          "arn:aws:ec2:*:*:security-group/*",
          "arn:aws:ec2:*::image/*"
        ]
      },
      {
        Sid    = "AllowManageOnlyOwnSquadInstances"
        Effect = "Allow"
        Action = [
          "ec2:StartInstances",
          "ec2:StopInstances",
          "ec2:RebootInstances",
          "ec2:TerminateInstances"
        ]
        Resource = "arn:aws:ec2:*:*:instance/*"
        Condition = {
          StringEquals = {
            "aws:ResourceTag/Squad" = "$${aws:PrincipalTag/Squad}"
          }
        }
      },
      {
        Sid    = "DenySquadPrivilegeEscalationOrTagTampering"
        Effect = "Deny"
        Action = [
          "iam:TagUser",
          "iam:UntagUser",
          "ec2:CreateTags",
          "ec2:DeleteTags"
        ]
        Resource = "*"
        Condition = {
          "ForAnyValue:StringEquals" = {
            "aws:TagKeys" = ["Squad", "Env"]
          }
        }
      }
    ]
  })

  tags = var.tags
}

# 3. Dedicated Squad ABAC Role (Assumed by developers; passes PrincipalTag/Squad into session)
resource "aws_iam_role" "squad_developer" {
  name = "Rahbar-I5-Squad-Developer-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowDevelopersToAssumeSquadRole"
        Effect = "Allow"
        Principal = {
          AWS = [
            for dev in keys(var.developer_squads) :
            "arn:aws:iam::${data.aws_caller_identity.current.account_id}:user/${dev}"
          ]
        }
        Action = ["sts:AssumeRole", "sts:TagSession"]
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "squad_abac_attach" {
  role       = aws_iam_role.squad_developer.name
  policy_arn = aws_iam_policy.squad_abac.arn
}

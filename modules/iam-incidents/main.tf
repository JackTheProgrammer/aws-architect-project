data "aws_caller_identity" "current" {}

# Incident 1 Fix: Missing iam:PassRole when launching EC2 with an Instance Profile
resource "aws_iam_policy" "inc1_passrole_fixed" {
  name        = "Rahbar-I8-Inc1-PassRole-Fixed"
  description = "Fixes EC2 launch failure by granting scoped iam:PassRole for EC2 service."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["ec2:RunInstances"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["iam:PassRole"]
        Resource = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/Rahbar-I3-*"
        Condition = {
          StringEquals = {
            "iam:PassedToService" = "amazonaws.com"
          }
        }
      }
    ]
  })
  tags = var.tags
}

# Incident 2 Fix: Missing s3:ListBucket (bucket ARN) alongside s3:GetObject (object ARN)
resource "aws_iam_policy" "inc2_s3_list_fixed" {
  name        = "Rahbar-I8-Inc2-S3ListBucket-Fixed"
  description = "Fixes S3 folder listing failure by separating bucket-level ListBucket from object-level GetObject."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = "arn:aws:s3:::${var.bucket_name}"
        Condition = {
          StringLike = {
            "s3:prefix" = ["photos/*"]
          }
        }
      },
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject"]
        Resource = "arn:aws:s3:::${var.bucket_name}/photos/*"
      }
    ]
  })
  tags = var.tags
}

# Incident 3 Fix: Global IAM actions blocked by Region-Restriction Deny unless us-east-1 / global services exempted
resource "aws_iam_policy" "inc3_region_global_fixed" {
  name        = "Rahbar-I8-Inc3-GlobalServiceRegion-Fixed"
  description = "Fixes IAM/STS failures under region restriction by exempting global control-plane services via NotAction."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["iam:ListUsers", "sts:GetCallerIdentity", "ec2:DescribeInstances"]
        Resource = "*"
      },
      {
        Effect    = "Deny"
        NotAction = ["iam:*", "sts:*", "organizations:*", "budgets:*", "ce:*"]
        Resource  = "*"
        Condition = {
          StringNotEquals = {
            "aws:RequestedRegion" = ["ap-southeast-2", "ap-south-1", "ap-southeast-1"]
          }
        }
      }
    ]
  })
  tags = var.tags
}

# Incident 4 Fix: KMS-encrypted S3 read failing because role lacked kms:Decrypt
resource "aws_iam_policy" "inc4_kms_decrypt_fixed" {
  name        = "Rahbar-I8-Inc4-KmsDecrypt-Fixed"
  description = "Fixes AccessDenied on SSE-KMS S3 objects by adding kms:Decrypt scoped to S3 viaService."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject"]
        Resource = "arn:aws:s3:::${var.bucket_name}/reports/*"
      },
      {
        Effect   = "Allow"
        Action   = ["kms:Decrypt", "kms:GenerateDataKey"]
        Resource = "*"
        Condition = {
          StringLike = {
            "kms:ViaService" = "s3.*.amazonaws.com"
          }
        }
      }
    ]
  })
  tags = var.tags
}

# Incident 5 Fix: Wrong Trust Principal (amazonaws.com instead of amazonaws.com)
resource "aws_iam_role" "inc5_lambda_trust_fixed" {
  name = "Rahbar-I8-Inc5-LambdaTrust-Fixed"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
  tags = var.tags
}

# Incident 6 Fix: Confused Deputy / ExternalId condition matching vendor requirement
resource "aws_iam_role" "inc6_external_id_fixed" {
  name = "Rahbar-I8-Inc6-ExternalId-Fixed"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "sts:ExternalId" = "rahbar-vendor-9941"
          }
        }
      }
    ]
  })
  tags = var.tags
}

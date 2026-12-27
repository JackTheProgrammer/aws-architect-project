locals {
  workloads = {
    notes-api = {
      read_prefixes  = ["photos"]
      write_prefixes = ["photos"]
      list_prefixes  = ["photos/"]
    }

    tasks-api = {
      read_prefixes  = ["pod"]
      write_prefixes = ["pod"]
      list_prefixes  = ["pod/"]
    }

    nightly-reconciliation = {
      read_prefixes  = ["photos", "pod"]
      write_prefixes = ["reports"]
      list_prefixes  = ["photos/", "pod/", "reports/"]
    }
  }

  bucket_arn = aws_s3_bucket.workload_data.arn
}

resource "aws_s3_bucket" "workload_data" {
  bucket        = var.bucket_name
  force_destroy = true
  tags          = var.tags
}

resource "aws_s3_bucket_public_access_block" "workload_data" {
  bucket                  = aws_s3_bucket.workload_data.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "workload_data" {
  bucket = aws_s3_bucket.workload_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "workload_data" {
  bucket = aws_s3_bucket.workload_data.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_iam_role" "workload" {
  for_each = local.workloads

  name = "Rahbar-I3-${each.key}-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })

  tags = merge(var.tags, {
    Workload = each.key
    Purpose  = "I3-workload-identity"
  })
}

resource "aws_iam_instance_profile" "workload" {
  for_each = local.workloads

  name = "Rahbar-I3-${each.key}-Profile"
  role = aws_iam_role.workload[each.key].name
  tags = var.tags
}

resource "aws_iam_role_policy" "workload_s3" {
  for_each = local.workloads

  name = "Rahbar-I3-${each.key}-S3-Prefix-Access"
  role = aws_iam_role.workload[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = concat(
      [
        {
          Sid      = "ListOnlyAssignedPrefixes"
          Effect   = "Allow"
          Action   = ["s3:ListBucket"]
          Resource = local.bucket_arn
          Condition = {
            StringLike = {
              "s3:prefix" = flatten([
                for prefix in each.value.list_prefixes : [
                  prefix,
                  "${prefix}*"
                ]
              ])
            }
          }
        }
      ],

      length(each.value.read_prefixes) > 0 ? [
        {
          Sid    = "ReadOnlyAssignedObjects"
          Effect = "Allow"
          Action = ["s3:GetObject"]
          Resource = [
            for prefix in each.value.read_prefixes :
            "${local.bucket_arn}/${prefix}/*"
          ]
        }
      ] : [],

      length(each.value.write_prefixes) > 0 ? [
        {
          Sid    = "WriteOnlyAssignedObjects"
          Effect = "Allow"
          Action = ["s3:PutObject"]
          Resource = [
            for prefix in each.value.write_prefixes :
            "${local.bucket_arn}/${prefix}/*"
          ]
        }
      ] : []
    )
  })
}

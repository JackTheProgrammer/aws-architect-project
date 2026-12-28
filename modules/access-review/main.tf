resource "aws_iam_policy" "shrunk_reporting_policy" {
  name        = "Rahbar-I7-Shrunk-Reporting-LeastPrivilege"
  description = "Least-privilege policy shrunk from broad s3:* and ec2:* down to observed CloudTrail usage."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AllowDescribeInstancesOnly"
        Effect   = "Allow"
        Action   = ["ec2:DescribeInstances"]
        Resource = "*"
      },
      {
        Sid      = "AllowListReportsPrefixOnly"
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = "arn:aws:s3:::${var.bucket_name}"
        Condition = {
          StringLike = {
            "s3:prefix" = ["reports/*"]
          }
        }
      },
      {
        Sid      = "AllowReadReportsObjectsOnly"
        Effect   = "Allow"
        Action   = ["s3:GetObject"]
        Resource = "arn:aws:s3:::${var.bucket_name}/reports/*"
      }
    ]
  })

  tags = var.tags
}

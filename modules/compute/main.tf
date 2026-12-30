# 1. Enforce Default EBS Encryption across the entire region
resource "aws_ebs_encryption_by_default" "this" {
  enabled = true
}

# 2. Enforce IMDSv2 (http_tokens = required) as account default for new EC2 instances
resource "aws_ec2_instance_metadata_defaults" "this" {
  http_tokens                 = "required"
  http_put_response_hop_limit = 1
  http_endpoint               = "enabled"
}

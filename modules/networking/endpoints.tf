data "aws_region" "current" {}

# 1. Free S3 Gateway Endpoint (Keeps S3 traffic inside AWS backbone & eliminates NAT data fees)
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.name}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.app.id, aws_route_table.db.id]

  tags = merge(var.tags, {
    Name = "rahbar-vpce-s3-gateway"
  })
}

# 2. Bastion-Free EC2 SSM Role & Instance Profile (Zero SSH / Port 22 required)
resource "aws_iam_role" "ssm_ec2" {
  name = "Rahbar-N5-BastionFree-SSM-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.ssm_ec2.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ssm_ec2" {
  name = "Rahbar-N5-BastionFree-SSM-Profile"
  role = aws_iam_role.ssm_ec2.name
  tags = var.tags
}

# Account-wide VPC Block Public Access (Bidirectional mode blocks unintended IGW paths)
# Note: Applied with an exclusion on the VPC/Public tier where ALB & NAT Gateways reside,
# while keeping Private App & Isolated DB tiers strictly shielded from accidental IGW attachment.
resource "aws_vpc_block_public_access_options" "this" {
  internet_gateway_block_mode = "block-bidirectional"
}

resource "aws_vpc_block_public_access_exclusion" "public_ingress_tier" {
  vpc_id                          = aws_vpc.this.id
  internet_gateway_exclusion_mode = "allow-bidirectional"

  tags = merge(var.tags, {
    Name   = "rahbar-vpc-bpa-exclusion"
    Reason = "Permits Public ALB and NAT Gateway ingress/egress while blocking unapproved VPCs"
  })

  depends_on = [aws_vpc_block_public_access_options.this]
}

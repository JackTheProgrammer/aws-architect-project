resource "aws_egress_only_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = merge(var.tags, { Name = "rahbar-eigw" })
}

resource "aws_route" "public_ipv6_default" {
  route_table_id              = aws_route_table.public.id
  destination_ipv6_cidr_block = "::/0"
  gateway_id                  = aws_internet_gateway.this.id
}

resource "aws_route" "app_ipv6_egress" {
  route_table_id                  = aws_route_table.app.id
  destination_ipv6_cidr_block     = "::/0"
  egress_only_gateway_id = aws_egress_only_internet_gateway.this.id
}

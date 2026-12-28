output "vpc_id" {
  value = aws_vpc.this.id
}

output "vpc_cidr" {
  value = aws_vpc.this.cidr_block
}

output "internet_gateway_id" {
  value = aws_internet_gateway.this.id
}

output "public_subnet_ids" {
  value = aws_subnet.public[*].id
}

output "app_subnet_ids" {
  value = aws_subnet.app[*].id
}

output "db_subnet_ids" {
  value = aws_subnet.db[*].id
}

output "public_route_table_id" {
  value = aws_route_table.public.id
}

output "app_route_table_id" {
  value = aws_route_table.app.id
}

output "db_route_table_id" {
  value = aws_route_table.db.id
}

output "nat_gateway_id" {
  value = aws_nat_gateway.this.id
}

output "nat_public_ip" {
  value = aws_eip.nat.public_ip
}

output "security_group_ids" {
  value = {
    alb = aws_security_group.alb.id
    app = aws_security_group.app.id
    db  = aws_security_group.db.id
  }
}

output "db_nacl_id" {
  value = aws_network_acl.db.id
}

output "vpc_flow_log_id" {
  value = aws_flow_log.this.id
}


output "s3_endpoint_id" {
  value = aws_vpc_endpoint.s3.id
}

output "ssm_instance_profile_arn" {
  value = aws_iam_instance_profile.ssm_ec2.arn
}

output "vpc_bpa_exclusion_id" {
  value = aws_vpc_block_public_access_exclusion.public_ingress_tier.id
}

output "vpc_ipv6_cidr" {
  value = aws_vpc.this.ipv6_cidr_block
}

output "egress_only_igw_id" {
  value = aws_egress_only_internet_gateway.this.id
}

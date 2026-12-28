output "vpc_id" {
  value = module.networking.vpc_id
}

output "vpc_cidr" {
  value = module.networking.vpc_cidr
}

output "internet_gateway_id" {
  value = module.networking.internet_gateway_id
}

output "public_subnet_ids" {
  value = module.networking.public_subnet_ids
}

output "app_subnet_ids" {
  value = module.networking.app_subnet_ids
}

output "db_subnet_ids" {
  value = module.networking.db_subnet_ids
}

output "public_route_table_id" {
  value = module.networking.public_route_table_id
}

output "app_route_table_id" {
  value = module.networking.app_route_table_id
}

output "db_route_table_id" {
  value = module.networking.db_route_table_id
}

output "nat_gateway_id" {
  value = module.networking.nat_gateway_id
}

output "nat_public_ip" {
  value = module.networking.nat_public_ip
}

output "security_group_ids" {
  value = module.networking.security_group_ids
}

output "db_nacl_id" {
  value = module.networking.db_nacl_id
}

output "vpc_flow_log_id" {
  value = module.networking.vpc_flow_log_id
}


output "s3_endpoint_id" {
  value = module.networking.s3_endpoint_id
}

output "ssm_instance_profile_arn" {
  value = module.networking.ssm_instance_profile_arn
}

output "vpc_bpa_exclusion_id" {
  value = module.networking.vpc_bpa_exclusion_id
}

output "vpc_ipv6_cidr" {
  value = module.networking.vpc_ipv6_cidr
}

output "egress_only_igw_id" {
  value = module.networking.egress_only_igw_id
}

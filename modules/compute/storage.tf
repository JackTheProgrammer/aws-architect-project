data "aws_availability_zones" "available" {
  state = "available"
}

# Dedicated PostgreSQL Data Volume (gp3 decouples IOPS & throughput from capacity)
resource "aws_ebs_volume" "postgres_data" {
  availability_zone = data.aws_availability_zones.available.names[0]
  size              = 50
  type              = "gp3"
  iops              = 3000
  throughput        = 250
  encrypted         = true

  tags = merge(var.tags, {
    Name     = "rahbar-postgres-data-gp3"
    Workload = "postgresql-primary"
    Tier     = "isolated-db"
  })
}

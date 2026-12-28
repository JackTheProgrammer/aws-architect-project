data "aws_availability_zones" "available" {
  state = "available"
}

module "networking" {
  source = "../../modules/networking"

  azs = slice(data.aws_availability_zones.available.names, 0, 3)

  tags = {
    Project = "aws-architect-project"
    Track   = "track-2"
    Task    = "N1"
  }
}

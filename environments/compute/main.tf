module "compute" {
  source     = "../../modules/compute"
  aws_region = var.aws_region

  tags = {
    Project = "aws-architect-project"
    Track   = "track-3"
    Task    = "C1"
  }
}

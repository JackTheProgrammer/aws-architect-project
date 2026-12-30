provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "aws-architect-project"
      Track       = "track-3"
      Task        = "C1"
      ManagedBy   = "Terraform"
      Environment = "lab"
    }
  }
}

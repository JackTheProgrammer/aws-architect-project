provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "aws-architect-project"
      Track       = "track-2"
      Task        = "N1"
      ManagedBy   = "Terraform"
      Environment = "lab"
    }
  }
}

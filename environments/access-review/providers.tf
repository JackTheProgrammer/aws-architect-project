provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "aws-architect-project"
      Track       = "track-1"
      Task        = "I7"
      ManagedBy   = "Terraform"
      Environment = "lab"
    }
  }
}

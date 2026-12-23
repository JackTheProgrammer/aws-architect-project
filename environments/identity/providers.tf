provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "aws-architect-project"
      Environment = "Identity"
      ManagedBy   = "Terraform"
    }
  }
}
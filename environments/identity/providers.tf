provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = "bootcamp"
      Owner     = var.owner
      Env       = "lab"
      ManagedBy = "Terraform"
    }
  }
}

data "aws_caller_identity" "current" {}
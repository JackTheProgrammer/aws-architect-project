module "iam_incidents" {
  source      = "../../modules/iam-incidents"
  bucket_name = var.bucket_name

  tags = {
    Project = "aws-architect-project"
    Track   = "track-1"
    Task    = "I8"
  }
}

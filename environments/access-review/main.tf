module "access_review" {
  source      = "../../modules/access-review"
  bucket_name = var.bucket_name

  tags = {
    Project = "aws-architect-project"
    Track   = "track-1"
    Task    = "I7"
  }
}

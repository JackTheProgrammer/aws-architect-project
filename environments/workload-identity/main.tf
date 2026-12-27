module "workload_identity" {
  source = "../../modules/workload-identity"

  bucket_name = var.bucket_name

  tags = {
    Project = "aws-architect-project"
    Track   = "track-1"
    Task    = "I3"
  }
}

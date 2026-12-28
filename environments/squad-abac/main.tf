module "squad_abac" {
  source           = "../../modules/squad-abac"
  developer_squads = var.developer_squads

  tags = {
    Project = "aws-architect-project"
    Track   = "track-1"
    Task    = "I5"
  }
}

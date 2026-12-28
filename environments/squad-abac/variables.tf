variable "aws_region" {
  type    = string
  default = "ap-southeast-2"
}

variable "developer_squads" {
  type = map(string)
  default = {
    "rahbar-dev-01" = "tracking"
    "rahbar-dev-02" = "tracking"
    "rahbar-dev-03" = "pickups"
    "rahbar-dev-04" = "pickups"
  }
}

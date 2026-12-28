variable "developer_squads" {
  description = "Map of developer usernames to their assigned squad tag (tracking or pickups)."
  type        = map(string)
}

variable "tags" {
  description = "Common resource tags."
  type        = map(string)
  default     = {}
}

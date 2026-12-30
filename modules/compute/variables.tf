variable "aws_region" {
  description = "Primary AWS region."
  type        = string
  default     = "ap-southeast-2"
}

variable "tags" {
  description = "Common resource tags."
  type        = map(string)
  default     = {}
}

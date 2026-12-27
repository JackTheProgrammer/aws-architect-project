variable "bucket_name" {
  description = "Dedicated shared bucket for Rahbar workload data."
  type        = string
}

variable "tags" {
  description = "Common resource tags."
  type        = map(string)
  default     = {}
}

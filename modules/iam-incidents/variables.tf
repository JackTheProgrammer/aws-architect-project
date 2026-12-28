variable "bucket_name" {
  description = "Shared Rahbar workload bucket name."
  type        = string
}

variable "tags" {
  description = "Common resource tags."
  type        = map(string)
  default     = {}
}

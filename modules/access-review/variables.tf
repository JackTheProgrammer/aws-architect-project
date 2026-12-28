variable "bucket_name" {
  description = "Shared Rahbar workload bucket name for least-privilege policy scoping."
  type        = string
}

variable "tags" {
  description = "Common resource tags."
  type        = map(string)
  default     = {}
}

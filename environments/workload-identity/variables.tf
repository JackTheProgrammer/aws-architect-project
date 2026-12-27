variable "aws_region" {
  description = "AWS region for I3 workload identity resources."
  type        = string
  default     = "ap-southeast-2"
}

variable "bucket_name" {
  description = "Unique dedicated I3 bucket name."
  type        = string
}

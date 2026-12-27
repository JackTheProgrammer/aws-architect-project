
variable "name_prefix" {
  description = "Prefix used for IAM policy names."
  type        = string
}

variable "roles" {
  description = "IAM roles and their trust policies."
  type = map(object({
    description  = string
    trust_policy = string
    tags         = optional(map(string), {})
  }))
}

variable "users" {
  description = "IAM users and their assigned role names."
  type = map(object({
    role_name = string
    tags      = optional(map(string), {})
  }))
}

variable "policies" {
  description = "Customer-managed IAM policies and their role attachments."
  type = map(object({
    description = string
    policy_json = string
    role_names  = optional(list(string), [])
  }))
}

variable "managed_policy_attachments" {
  description = "AWS-managed IAM policies attached to IAM roles."
  type = map(object({
    role_name  = string
    policy_arn = string
  }))
  default = {}
}

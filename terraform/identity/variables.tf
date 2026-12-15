variable "project" {
  type    = string
  default = "landing-zone"
}

variable "region" {
  description = "Region where IAM Identity Center is enabled (must match the org's home region)."
  type        = string
  default     = "eu-west-2"
}

variable "state_bucket" {
  description = "Terraform state bucket (bootstrap output). Set as TF_VAR_state_bucket."
  type        = string
}


variable "users" {
  description = "Identity Center users: username => details and group names."
  type = map(object({
    given_name  = string
    family_name = string
    email       = string
    groups      = list(string)
  }))
    validation {
    condition     = alltrue([for u in values(var.users) : alltrue([for g in u.groups : contains(["PlatformAdmins", "SecurityAudit", "FinOps"], g)])])
    error_message = "Groups must be PlatformAdmins, SecurityAudit or FinOps."
  }
}
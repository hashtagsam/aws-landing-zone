variable "project" {
  type    = string
  default = "landing-zone"
}

variable "region" {
  type    = string
  default = "eu-west-2"
}

variable "state_bucket" {
  description = "Terraform state bucket (bootstrap output). Set by the Makefile / CI as TF_VAR_state_bucket."
  type        = string
}

variable "member_role_name" {
  description = "Role assumed in member accounts. Apply: OrganizationAccountAccessRole. CI plans: LandingZoneReadOnly."
  type        = string
  default     = "OrganizationAccountAccessRole"
}


variable "log_retention_days" {
  type    = number
  default = 365
}

variable "plan_role_arn" {
  description = "CI plan role (bootstrap output) trusted by LandingZoneReadOnly in member accounts. Set as TF_VAR_plan_role_arn."
  type        = string
}
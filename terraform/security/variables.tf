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

variable "manage_management_ebs_encryption" {
  description = "false if another stack (e.g. the Karpenter project) already manages EBS default encryption in the management account."
  type        = bool
  default     = false
}

variable "allowed_regions" {
  description = "Regions the Config aggregator collects from (match the region SCP)."
  type        = list(string)
  default     = ["eu-west-2"]
}
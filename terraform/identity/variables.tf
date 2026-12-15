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
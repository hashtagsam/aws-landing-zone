variable "project" {
  type    = string
  default = "landing-zone"
  validation {
    condition     = can(regex("^[a-z0-9-]{3,24}$", var.project))
    error_message = "Lowercase letters, digits and hyphens, 3-24 chars (it becomes part of an S3 bucket name)."
  }
}

variable "region" {
  type    = string
  default = "eu-west-2"
}


variable "github_org" {
  description = "GitHub user or org that owns the repo."
  type        = string
}

variable "github_repo" {
  type    = string
  default = "aws-landing-zone"
}

variable "github_environment" {
  description = "GitHub Environment (with required reviewers) allowed to use the apply role."
  type        = string
  default     = "management"
}

variable "create_github_oidc_provider" {
  description = "false if the account already has the GitHub OIDC provider (e.g. from another project)."
  type        = bool
  default     = true
}

variable "member_readonly_role_name" {
  description = "Read-only role in each member account that the plan role may assume."
  type        = string
  default     = "LandingZoneReadOnly"
}

variable "github_owner_id" {
  description = "Immutable numeric ID of the GitHub owner (gh api repos/OWNER/REPO --jq .owner.id)."
  type        = string
}

variable "github_repo_id" {
  description = "Immutable numeric ID of the repository (gh api repos/OWNER/REPO --jq .id)."
  type        = string
}
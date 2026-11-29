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
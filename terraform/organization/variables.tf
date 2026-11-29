variable "project" {
  type    = string
  default = "landing-zone"
}

variable "region" {
  description = "Home region: where the org-level services and Identity Center live."
  type        = string
  default     = "eu-west-2"
}

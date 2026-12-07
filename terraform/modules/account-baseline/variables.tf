variable "manage_ebs_encryption" {
  description = "false where another stack already manages EBS default encryption in this account/region."
  type        = bool
  default     = true
}
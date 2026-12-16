variable "project" {
  type    = string
  default = "landing-zone"
}

variable "region" {
  description = "Home region: where the org-level services and Identity Center live."
  type        = string
  default     = "eu-west-2"
}


variable "notification_email" {
  description = "Your email: budget/anomaly alerts, and the base for member-account emails via plus-addressing."
  type        = string
  sensitive   = true # redacted in plan output (CI job summaries are public)
  validation {
    condition     = can(regex("^[^@+]+@[^@]+$", var.notification_email))
    error_message = "A plain address without '+', e.g. you@gmail.com."
  }
}

variable "account_emails" {
  description = "Optional per-account email overrides, e.g. { sandbox = \"other@example.com\" }. Every AWS account needs a unique email."
  type        = map(string)
  default     = {}
  sensitive   = true
}

variable "allowed_regions" {
  description = "Regions member accounts may use (SCP). Must include var.region."
  type        = list(string)
  default     = ["eu-west-2"]
}

variable "monthly_budget_usd" {
  description = "Monthly budget per account, in USD."
  type        = map(number)
  default     = { management = 50, security = 10, prod = 20, nonprod = 20, sandbox = 10 }
}

variable "anomaly_threshold_usd" {
  type    = number
  default = 5
} # CI test
# CI test

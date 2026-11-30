# Organization stack (management account): the org itself, OUs, member
# accounts, SCPs, delegation of security services to the security account,
# and per-account budgets. Everything that only the management account can do.

terraform {
  required_version = ">= 1.10.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = ">= 6.0, < 7.0" }
  }
  # bucket/region/kms_key_id come from backend.hcl (written by `make init`)
  backend "s3" {
    key          = "organization/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = var.project, ManagedBy = "terraform", Stack = "organization" }
  }
}

data "aws_caller_identity" "current" {}

locals {
  management_account_id = data.aws_caller_identity.current.account_id

  # you@example.com -> you+aws-security@example.com (plus-addressing: one inbox)
  email_parts = split("@", var.notification_email)
  account_emails = {
    for name in keys(local.accounts) :
    name => lookup(var.account_emails, name, "${local.email_parts[0]}+aws-${name}@${local.email_parts[1]}")
  }
}
# Identity stack (management account): IAM Identity Center (SSO).
# People sign in once and pick an account + role; they get short-lived
# credentials. No IAM users, no access keys, no shared root passwords.
#
# Prerequisite (one click, can't be done by API): enable IAM Identity Center
# in the console, in var.region, AFTER the organization stack has run.

terraform {
  required_version = ">= 1.10.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = ">= 6.0, < 7.0" }
  }
  backend "s3" {
    key          = "identity/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = var.project, ManagedBy = "terraform", Stack = "identity" }
  }
}

data "terraform_remote_state" "org" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "organization/terraform.tfstate"
    region = var.region
  }
}

data "aws_ssoadmin_instances" "this" {}

locals {
  instance_arn      = one(data.aws_ssoadmin_instances.this.arns)
  identity_store_id = one(data.aws_ssoadmin_instances.this.identity_store_ids)
  accounts = merge(
    { management = data.terraform_remote_state.org.outputs.management_account_id },
    data.terraform_remote_state.org.outputs.account_ids,
  )
}
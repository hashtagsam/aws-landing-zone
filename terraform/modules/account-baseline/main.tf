# Account baseline: the settings every account in the org must have.
# Called once per account by the security stack, each with its own provider.
#   - S3 account-level Block Public Access
#   - EBS encryption by default
#   - AWS Config recorder -> central bucket in the security account
#   - LandingZoneReadOnly role for CI plans (member accounts only)

terraform {
  required_version = ">= 1.10.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = ">= 6.0, < 7.0" }
  }
}

data "aws_caller_identity" "this" {}

locals {
  account_id = data.aws_caller_identity.this.account_id
}

resource "aws_s3_account_public_access_block" "this" {
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_ebs_encryption_by_default" "this" {
  count   = var.manage_ebs_encryption ? 1 : 0
  enabled = true
}
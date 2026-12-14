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


#----------------------------------------------------------- AWS Config ---

data "aws_iam_policy_document" "config_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["config.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account_id]
    }
  }
}

resource "aws_iam_role" "config" {
  name               = "lz-config-recorder"
  assume_role_policy = data.aws_iam_policy_document.config_trust.json
}

resource "aws_iam_role_policy_attachment" "config" {
  role       = aws_iam_role.config.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWS_ConfigRole"
}

data "aws_iam_policy_document" "config_delivery" {
  statement {
    actions   = ["s3:PutObject"]
    resources = ["arn:aws:s3:::${var.config_bucket}/config/AWSLogs/${local.account_id}/*"]
  }
  statement {
    actions   = ["s3:GetBucketAcl", "s3:ListBucket"]
    resources = ["arn:aws:s3:::${var.config_bucket}"]
  }
}

resource "aws_iam_role_policy" "config_delivery" {
  name   = "deliver-to-central-bucket"
  role   = aws_iam_role.config.id
  policy = data.aws_iam_policy_document.config_delivery.json
}

# Lab-tuned: only security-relevant resource types, recorded once a day.
# Config bills per configuration item, so this keeps it to pennies.
resource "aws_config_configuration_recorder" "this" {
  #checkov:skip=CKV2_AWS_48:Lab-tuned subset of resource types to keep Config cost low
  name     = "lz-recorder"
  role_arn = aws_iam_role.config.arn

  recording_group {
    all_supported                 = false
    include_global_resource_types = false # only allowed with all_supported
    resource_types = concat(var.config_resource_types, var.record_iam ? [
      "AWS::IAM::Role", "AWS::IAM::Policy", "AWS::IAM::User",
    ] : [])
  }

  recording_mode {
    recording_frequency = "DAILY"
  }
}

resource "aws_config_delivery_channel" "this" {
  name           = "lz-delivery"
  s3_bucket_name = var.config_bucket
  s3_key_prefix  = "config"
  depends_on     = [aws_config_configuration_recorder.this, aws_iam_role_policy.config_delivery]
}

resource "aws_config_configuration_recorder_status" "this" {
  #checkov:skip=CKV2_AWS_45:Lab-tuned subset of resource types to keep Config cost low
  name       = aws_config_configuration_recorder.this.name
  is_enabled = true
  depends_on = [aws_config_delivery_channel.this]
}

#------------------------------------------------ CI read-only access ---
# The CI plan role (management account) may assume this, and only this, in
# member accounts. Plans on pull requests never hold write access anywhere.

data "aws_iam_policy_document" "readonly_trust" {
  count = var.plan_role_arn == "" ? 0 : 1
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "AWS"
      identifiers = [var.plan_role_arn]
    }
  }
}

resource "aws_iam_role" "readonly" {
  count                = var.plan_role_arn == "" ? 0 : 1
  name                 = "LandingZoneReadOnly"
  assume_role_policy   = data.aws_iam_policy_document.readonly_trust[0].json
  max_session_duration = 3600
}

resource "aws_iam_role_policy_attachment" "readonly" {
  count      = var.plan_role_arn == "" ? 0 : 1
  role       = aws_iam_role.readonly[0].name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

data "aws_iam_policy_document" "readonly_deny_data" {
  statement {
    effect = "Deny"
    actions = [
      "s3:GetObject", "s3:GetObjectVersion", "secretsmanager:GetSecretValue",
      "ssm:GetParameter", "ssm:GetParameters", "ssm:GetParametersByPath",
      "dynamodb:GetItem", "dynamodb:Query", "dynamodb:Scan", "kms:Decrypt",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "readonly_deny_data" {
  count  = var.plan_role_arn == "" ? 0 : 1
  name   = "deny-data-access"
  role   = aws_iam_role.readonly[0].id
  policy = data.aws_iam_policy_document.readonly_deny_data.json
}
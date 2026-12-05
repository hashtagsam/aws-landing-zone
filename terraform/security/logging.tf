# Central log archive in the SECURITY account: the organization CloudTrail and
# every account's Config history land here, out of reach of the accounts
# being audited (SCPs stop them touching the trail; they have no access here).

resource "aws_kms_key" "logs" {
  provider                = aws.security
  description             = "Organization CloudTrail logs"
  enable_key_rotation     = true
  deletion_window_in_days = 7
  policy                  = data.aws_iam_policy_document.logs_kms.json
}

resource "aws_kms_alias" "logs" {
  provider      = aws.security
  name          = "alias/lz-cloudtrail"
  target_key_id = aws_kms_key.logs.key_id
}

locals {
  trail_name = "lz-organization-trail"
  trail_arn  = "arn:aws:cloudtrail:${var.region}:${local.management_id}:trail/${local.trail_name}"
  bucket     = "lz-logs-${local.ids["security"]}-${var.region}"
}

data "aws_iam_policy_document" "logs_kms" {
  #checkov:skip=CKV_AWS_109:Key policy - "*" means this key only
  #checkov:skip=CKV_AWS_111:Key policy - "*" means this key only
  #checkov:skip=CKV_AWS_356:Key policy - "*" means this key only
  statement {
    sid       = "SecurityAccountAdmin"
    actions   = ["kms:*"]
    resources = ["*"]
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${local.ids["security"]}:root"]
    }
  }
  statement {
    sid       = "CloudTrailEncrypt"
    actions   = ["kms:GenerateDataKey*"]
    resources = ["*"]
    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }
    condition {
      test     = "StringLike"
      variable = "kms:EncryptionContext:aws:cloudtrail:arn"
      values   = ["arn:aws:cloudtrail:*:${local.management_id}:trail/*"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }
  }
  statement {
    sid       = "CloudTrailDescribe"
    actions   = ["kms:DescribeKey"]
    resources = ["*"]
    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }
  }
}

resource "aws_s3_bucket" "logs" {
  #checkov:skip=CKV_AWS_144:Cross-region replication - prod hardening, out of lab scope
  #checkov:skip=CKV2_AWS_62:Event notifications - not needed for an archive
  #checkov:skip=CKV_AWS_18:Access logging of the log bucket - would need a second bucket
  #checkov:skip=CKV_AWS_145:Trail objects use the CMK via the trail kms_key_id; Config snapshots use SSE-S3
  provider = aws.security
  bucket   = local.bucket
  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_ownership_controls" "logs" {
  provider = aws.security
  bucket   = aws_s3_bucket.logs.id
  rule {
    object_ownership = "BucketOwnerEnforced" # every object belongs to the security account
  }
}

resource "aws_s3_bucket_public_access_block" "logs" {
  provider                = aws.security
  bucket                  = aws_s3_bucket.logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "logs" {
  provider = aws.security
  bucket   = aws_s3_bucket.logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Default SSE-S3 for Config snapshots; CloudTrail writes with the KMS key above
resource "aws_s3_bucket_server_side_encryption_configuration" "logs" {
  provider = aws.security
  bucket   = aws_s3_bucket.logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "logs" {
  provider = aws.security
  bucket   = aws_s3_bucket.logs.id
  rule {
    id     = "archive-then-expire"
    status = "Enabled"
    filter {}
    transition {
      days          = 90
      storage_class = "GLACIER_IR"
    }
    expiration {
      days = var.log_retention_days
    }
    noncurrent_version_expiration {
      noncurrent_days = 30
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
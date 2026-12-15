# The same baseline in every account. One module block per account because
# Terraform providers can't be chosen dynamically (no for_each over providers).

locals {
  baseline = {
    config_bucket = aws_s3_bucket.logs.id
  }
}

module "baseline_management" {
  source        = "../modules/account-baseline"
  config_bucket = local.baseline.config_bucket
  # Your own credentials already work here; no CI read-only role needed
  plan_role_arn = ""
  # Another project in this account may already manage EBS default encryption
  manage_ebs_encryption = var.manage_management_ebs_encryption
  depends_on            = [aws_s3_bucket_policy.logs]
}

module "baseline_security" {
  source        = "../modules/account-baseline"
  providers     = { aws = aws.security }
  config_bucket = local.baseline.config_bucket
  plan_role_arn = var.plan_role_arn
  depends_on    = [aws_s3_bucket_policy.logs]
}

module "baseline_prod" {
  source        = "../modules/account-baseline"
  providers     = { aws = aws.prod }
  config_bucket = local.baseline.config_bucket
  plan_role_arn = var.plan_role_arn
  depends_on    = [aws_s3_bucket_policy.logs]
}

module "baseline_nonprod" {
  source        = "../modules/account-baseline"
  providers     = { aws = aws.nonprod }
  config_bucket = local.baseline.config_bucket
  plan_role_arn = var.plan_role_arn
  depends_on    = [aws_s3_bucket_policy.logs]
}

module "baseline_sandbox" {
  source        = "../modules/account-baseline"
  providers     = { aws = aws.sandbox }
  config_bucket = local.baseline.config_bucket
  plan_role_arn = var.plan_role_arn
  depends_on    = [aws_s3_bucket_policy.logs]
}
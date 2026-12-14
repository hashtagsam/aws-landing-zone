# The same baseline in every account. One module block per account because
# Terraform providers can't be chosen dynamically (no for_each over providers).

module "baseline_sandbox" {
  source        = "../modules/account-baseline"
  providers     = { aws = aws.sandbox }
  config_bucket = aws_s3_bucket.logs.id
  depends_on    = [aws_s3_bucket_policy.logs]
  plan_role_arn = var.plan_role_arn
}
# The same baseline in every account. One module block per account because
# Terraform providers can't be chosen dynamically (no for_each over providers).

module "baseline_sandbox" {
  source    = "../modules/account-baseline"
  providers = { aws = aws.sandbox }
}
# The organization, its OU tree and the member accounts.
#
#   Root (management account sits here; SCPs never apply to it)
#   ├── Security        lz-security   (log archive + security tooling)
#   ├── Workloads
#   │   ├── Prod        lz-prod
#   │   └── NonProd     lz-nonprod
#   └── Sandbox         lz-sandbox    (experiments, cost-capped)

resource "aws_organizations_organization" "this" {
  feature_set = "ALL" # SCPs and service integrations need ALL, not just billing

  # Services allowed to work across the org (trusted access)
  aws_service_access_principals = [
    "account.amazonaws.com",
    "cloudtrail.amazonaws.com",
    "config.amazonaws.com",
    "config-multiaccountsetup.amazonaws.com",
    "guardduty.amazonaws.com",
    "securityhub.amazonaws.com",
    "sso.amazonaws.com",
  ]
  enabled_policy_types = ["SERVICE_CONTROL_POLICY"]

  lifecycle {
    prevent_destroy = true
  }
}

locals {
  root_id = aws_organizations_organization.this.roots[0].id
}


# ------The Organization Units -----------
# Security, Workloads and Sandbox sit at the root
# Prod and NonProd OUs sit under Workloads

resource "aws_organizations_organizational_unit" "top" {
  for_each  = toset(["Security", "Workloads", "Sandbox"])
  name      = each.key
  parent_id = local.root_id
}

resource "aws_organizations_organizational_unit" "workloads" {
  for_each  = toset(["Prod", "NonProd"])
  name      = each.key
  parent_id = aws_organizations_organizational_unit.top["Workloads"].id
}
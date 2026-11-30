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

# -----------------
locals {
  ou_ids = {
    security = aws_organizations_organizational_unit.top["Security"].id
    sandbox  = aws_organizations_organizational_unit.top["Sandbox"].id
    prod     = aws_organizations_organizational_unit.workloads["Prod"].id
    nonprod  = aws_organizations_organizational_unit.workloads["NonProd"].id
  }
  # Fixed set: the security stack has one provider per account, by these keys
  accounts = {
    security = "lz-security"
    prod     = "lz-prod"
    nonprod  = "lz-nonprod"
    sandbox  = "lz-sandbox"
  }
}


# Created without a sign-up, card or phone check: the management account pays.
# Deleting one CLOSES the AWS account (90-day suspension), so they are locked
# here and by a conftest policy; closing is a deliberate manual act.
resource "aws_organizations_account" "this" {
  for_each                   = local.accounts
  name                       = each.value
  email                      = local.account_emails[each.key]
  parent_id                  = local.ou_ids[each.key]
  role_name                  = "OrganizationAccountAccessRole"
  iam_user_access_to_billing = "DENY"
  close_on_deletion          = true

  lifecycle {
    prevent_destroy = true
    # role_name/billing can't be read back after creation; a changed email would
    # force a REPLACE (= close the account), so changes to it are ignored too
    ignore_changes = [role_name, iam_user_access_to_billing, email]
  }
}

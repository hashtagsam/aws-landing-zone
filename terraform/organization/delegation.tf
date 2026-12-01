# Delegated administration: the security account, not the management
# account, runs GuardDuty, Security Hub and the Config aggregator for the whole
# org. Day-to-day security work then never needs the management account.

# Both services must be on in the management account before delegating
resource "aws_guardduty_detector" "management" {
  #checkov:skip=CKV2_AWS_3:Org-wide config is in the security stack (aws_guardduty_organization_configuration)
  enable = true
}

resource "aws_securityhub_account" "management" {
  enable_default_standards = false # standards are managed centrally
}

resource "aws_guardduty_organization_admin_account" "security" {
  admin_account_id = aws_organizations_account.this["security"].id
  depends_on       = [aws_organizations_organization.this, aws_guardduty_detector.management]
}

resource "aws_securityhub_organization_admin_account" "security" {
  admin_account_id = aws_organizations_account.this["security"].id
  depends_on       = [aws_organizations_organization.this, aws_securityhub_account.management]
}

resource "aws_organizations_delegated_administrator" "config" {
  account_id        = aws_organizations_account.this["security"].id
  service_principal = "config.amazonaws.com"
  depends_on        = [aws_organizations_organization.this]
}
# Org-wide detection, administered from the SECURITY account (delegated by
# the organization stack). One place to see every finding in every account.

#------------------------------------------------------------ GuardDuty ---
# Designating the delegated admin enables GuardDuty in the security account,
# so its detector is looked up rather than created.
data "aws_guardduty_detector" "security" {
  provider = aws.security
}

resource "aws_guardduty_organization_configuration" "this" {
  provider                         = aws.security
  detector_id                      = data.aws_guardduty_detector.security.id
  auto_enable_organization_members = "ALL" # existing and future accounts
}
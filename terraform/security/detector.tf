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


#---------------------------------------------------------- Security Hub ---
# Security Hub is enabled in the security account by the delegation too.
# New accounts join automatically with the default standards (AWS
# Foundational Security Best Practices); existing ones are added explicitly.
resource "aws_securityhub_organization_configuration" "this" {
  provider              = aws.security
  auto_enable           = true
  auto_enable_standards = "DEFAULT"
}

resource "aws_securityhub_member" "this" {
  for_each   = { for k, id in merge(local.ids, { management = local.management_id }) : k => id if k != "security" }
  provider   = aws.security
  account_id = each.value
  depends_on = [aws_securityhub_organization_configuration.this]
}


#------------------------------------------------- Config aggregator ---
# Read-only, org-wide view of every account's recorded configuration
data "aws_iam_policy_document" "aggregator_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["config.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "aggregator" {
  provider           = aws.security
  name               = "lz-config-aggregator"
  assume_role_policy = data.aws_iam_policy_document.aggregator_trust.json
}

resource "aws_iam_role_policy_attachment" "aggregator" {
  provider   = aws.security
  role       = aws_iam_role.aggregator.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSConfigRoleForOrganizations"
}

resource "aws_config_configuration_aggregator" "org" {
  provider = aws.security
  name     = "lz-organization"
  organization_aggregation_source {
    all_regions = false
    regions     = var.allowed_regions
    role_arn    = aws_iam_role.aggregator.arn
  }
  depends_on = [aws_iam_role_policy_attachment.aggregator]
}
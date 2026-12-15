# Identity stack (management account): IAM Identity Center (SSO).
# People sign in once and pick an account + role; they get short-lived
# credentials. No IAM users, no access keys, no shared root passwords.
#
# Prerequisite (one click, can't be done by API): enable IAM Identity Center
# in the console, in var.region, AFTER the organization stack has run.

terraform {
  required_version = ">= 1.10.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = ">= 6.0, < 7.0" }
  }
  backend "s3" {
    key          = "identity/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = var.project, ManagedBy = "terraform", Stack = "identity" }
  }
}

data "terraform_remote_state" "org" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "organization/terraform.tfstate"
    region = var.region
  }
}

data "aws_ssoadmin_instances" "this" {}

locals {
  instance_arn      = one(data.aws_ssoadmin_instances.this.arns)
  identity_store_id = one(data.aws_ssoadmin_instances.this.identity_store_ids)
  accounts = merge(
    { management = data.terraform_remote_state.org.outputs.management_account_id },
    data.terraform_remote_state.org.outputs.account_ids,
  )
}


#----------------------------------------------------- permission sets ---
# A permission set = an IAM role template that Identity Center creates in each
# account it's assigned to. Short sessions limit the value of stolen tokens.

locals {
    permission_sets = {
    AdministratorAccess = { description = "Full admin, 1-hour sessions", duration = "PT1H", policy = "AdministratorAccess" }
    ReadOnlyAccess      = { description = "Read-only, for audit and troubleshooting", duration = "PT4H", policy = "ReadOnlyAccess" }
    Billing             = { description = "Cost and billing views", duration = "PT4H", policy = "job-function/Billing" }
  }
}

resource "aws_ssoadmin_permission_set" "this" {
  for_each         = local.permission_sets
  name             = each.key
  description      = each.value.description
  instance_arn     = local.instance_arn
  session_duration = each.value.duration
}

resource "aws_ssoadmin_managed_policy_attachment" "this" {
  #checkov:skip=CKV_AWS_274:Admin permission set is intended; limited to PlatformAdmins, 1-hour sessions, MFA
  for_each           = local.permission_sets
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.this[each.key].arn
  managed_policy_arn = "arn:aws:iam::aws:policy/${each.value.policy}"
}

#---------------------------------------------------- groups and users ---
# Access is granted to GROUPS, never to individual users: joining or leaving
# a team is one membership change, and reviews read like an org chart.

locals {
  groups = {
    PlatformAdmins = "Administer every account"
    SecurityAudit  = "Read-only across every account"
    FinOps         = "Billing and cost views"
  }

  # group => { permission set, accounts }
  access = {
    PlatformAdmins = { permission_set = "AdministratorAccess", accounts = keys(local.accounts) }
    SecurityAudit  = { permission_set = "ReadOnlyAccess", accounts = keys(local.accounts) }
    FinOps         = { permission_set = "Billing", accounts = ["management"] }
  }

  assignments = merge([
    for group, a in local.access : {
      for acct in a.accounts : "${group}/${acct}" => { group = group, permission_set = a.permission_set, account = acct }
    }
  ]...)
}

resource "aws_identitystore_group" "this" {
  for_each          = local.groups
  identity_store_id = local.identity_store_id
  display_name      = each.key
  description       = each.value
}

resource "aws_identitystore_user" "this" {
  for_each          = var.users
  identity_store_id = local.identity_store_id
  user_name         = each.key
  display_name      = "${each.value.given_name} ${each.value.family_name}"

  name {
    given_name  = each.value.given_name
    family_name = each.value.family_name
  }

  emails {
    value   = each.value.email
    primary = true
  }
}

locals {
  memberships = merge([
    for user, u in var.users : { for g in u.groups : "${user}/${g}" => { user = user, group = g } }
  ]...)
}

resource "aws_identitystore_group_membership" "this" {
  for_each          = local.memberships
  identity_store_id = local.identity_store_id
  group_id          = aws_identitystore_group.this[each.value.group].group_id
  member_id         = aws_identitystore_user.this[each.value.user].user_id
}

resource "aws_ssoadmin_account_assignment" "this" {
  for_each           = local.assignments
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.this[each.value.permission_set].arn
  principal_type     = "GROUP"
  principal_id       = aws_identitystore_group.this[each.value.group].group_id
  target_type        = "AWS_ACCOUNT"
  target_id          = local.accounts[each.value.account]
  depends_on         = [aws_ssoadmin_managed_policy_attachment.this]
}


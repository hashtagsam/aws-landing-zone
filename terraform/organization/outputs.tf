# Read by the security and identity stacks through terraform_remote_state

output "organization_id" {
  value = aws_organizations_organization.this.id
}

output "management_account_id" {
  value = local.management_account_id
}

output "account_ids" {
  description = "Member account IDs by key (security, prod, nonprod, sandbox)."
  value       = { for k, a in aws_organizations_account.this : k => a.id }
}

output "ou_ids" {
  value = local.ou_ids
}
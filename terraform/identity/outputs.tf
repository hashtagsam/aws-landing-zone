output "identity_store_id" {
  value = local.identity_store_id
}

output "permission_sets" {
  value = { for k, p in aws_ssoadmin_permission_set.this : k => p.arn }
}
output "account_id" {
  value = local.account_id
}


output "config_role_arn" {
  value = aws_iam_role.config.arn
}
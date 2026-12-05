# TEMPORARY: proves the aliased provider lands in the security account
data "aws_caller_identity" "security" {
  provider = aws.security
}

output "whoami_in_security" {
  value = data.aws_caller_identity.security.arn
}
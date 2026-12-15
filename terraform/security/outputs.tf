output "log_bucket" {
  value = aws_s3_bucket.logs.id
}

output "organization_trail_arn" {
  value = aws_cloudtrail.org.arn
}

output "guardduty_detector_id" {
  value = data.aws_guardduty_detector.security.id
}
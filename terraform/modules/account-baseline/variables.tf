variable "manage_ebs_encryption" {
  description = "false where another stack already manages EBS default encryption in this account/region."
  type        = bool
  default     = true
}

variable "config_bucket" {
  description = "Central log bucket (security account) that Config delivers to."
  type        = string
}

variable "record_iam" {
  description = "Also record IAM (global) resources. Enable in each account's home region only, to avoid duplicates."
  type        = bool
  default     = true
}

variable "config_resource_types" {
  description = "Resource types Config records (lab-tuned subset)."
  type        = list(string)
  default = [
    "AWS::EC2::SecurityGroup",
    "AWS::EC2::Instance",
    "AWS::EC2::Volume",
    "AWS::EC2::VPC",
    "AWS::S3::Bucket",
    "AWS::KMS::Key",
    "AWS::CloudTrail::Trail",
    "AWS::EKS::Cluster",
    "AWS::RDS::DBInstance",
    "AWS::Lambda::Function",
  ]
}

variable "plan_role_arn" {
  description = "CI plan role allowed to assume LandingZoneReadOnly. Empty = don't create the role (management account)."
  type        = string
  default     = ""
}
# Bootstrap (management account): encrypted remote state + keyless GitHub
# Actions roles. Run once, locally, with admin credentials. Local state on
# purpose: it creates the bucket every other stack stores its state in.

terraform {
  required_version = ">= 1.10.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.0" }
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = var.project, ManagedBy = "terraform", Stack = "bootstrap" }
  }
}

data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
}
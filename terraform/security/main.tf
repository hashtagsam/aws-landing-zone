# Security stack: org-wide logging and detection, run from the management
# account but acting IN each account through one provider per account.
#   logging.tf    - central log bucket + KMS key (security account), org trail
#   detection.tf  - GuardDuty, Security Hub, Config aggregator (security account)
#   baselines.tf  - account baseline in every account

terraform {
  required_version = ">= 1.10.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = ">= 6.0, < 7.0" }
  }
  backend "s3" {
    key          = "security/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}

# Account IDs come from the organization stack's state, never typed by hand
data "terraform_remote_state" "org" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "organization/terraform.tfstate"
    region = var.region
  }
}

locals {
  org_id        = data.terraform_remote_state.org.outputs.organization_id
  management_id = data.terraform_remote_state.org.outputs.management_account_id
  ids           = data.terraform_remote_state.org.outputs.account_ids
  tags          = { Project = var.project, ManagedBy = "terraform", Stack = "security" }
  all_ids       = concat([local.management_id], values(local.ids))
}

# Management account: your own credentials
provider "aws" {
  region = var.region
  default_tags { tags = local.tags }
}

# Member accounts: assume a role in each. Apply uses OrganizationAccountAccessRole
# (created with every account); CI plans set member_role_name=LandingZoneReadOnly.
provider "aws" {
  alias  = "security"
  region = var.region
  assume_role { role_arn = "arn:aws:iam::${local.ids["security"]}:role/${var.member_role_name}" }
  default_tags { tags = local.tags }
}

provider "aws" {
  alias  = "prod"
  region = var.region
  assume_role { role_arn = "arn:aws:iam::${local.ids["prod"]}:role/${var.member_role_name}" }
  default_tags { tags = local.tags }
}

provider "aws" {
  alias  = "nonprod"
  region = var.region
  assume_role { role_arn = "arn:aws:iam::${local.ids["nonprod"]}:role/${var.member_role_name}" }
  default_tags { tags = local.tags }
}


provider "aws" {
  alias  = "sandbox"
  region = var.region
  assume_role { role_arn = "arn:aws:iam::${local.ids["sandbox"]}:role/${var.member_role_name}" }
  default_tags { tags = local.tags }
}
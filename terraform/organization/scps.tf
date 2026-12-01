# Service control policies: the maximum permissions any principal in a member
# account can have, whatever its IAM policies say. They never apply to the
# management account, and they don't apply to AWS service-linked roles.

# Terraform reaches member accounts through OrganizationAccountAccessRole, so
# that role is the single break-glass exception to the baseline protection.

locals {
  breakglass_role = "arn:aws:iam::*:role/OrganizationAccountAccessRole"
  baseline_roles = [
    "arn:aws:iam::*:role/OrganizationAccountAccessRole",
    "arn:aws:iam::*:role/LandingZoneReadOnly",
    "arn:aws:iam::*:role/lz-config-recorder",
  ]

  scps = {
    # 1. Identity: stay in the org, no root user, no long-lived IAM users (SSO only)
    "lz-identity-guardrails" = {
      description = "Deny leaving the org, root user activity and IAM user/key creation"
      targets     = { root = local.root_id }
      content = {
        Version = "2012-10-17"
        Statement = [
          { Sid = "DenyLeaveOrg", Effect = "Deny", Action = "organizations:LeaveOrganization", Resource = "*" },
          {
            Sid       = "DenyRootUser", Effect = "Deny", Action = "*", Resource = "*"
            Condition = { ArnLike = { "aws:PrincipalArn" = "arn:aws:iam::*:root" } }
          },
          {
            Sid    = "DenyIamUsers", Effect = "Deny", Resource = "*"
            Action = ["iam:CreateUser", "iam:CreateAccessKey", "iam:CreateLoginProfile"]
          },
        ]
      }
    }

    # 2. Detection: nobody but the landing zone can switch off or tamper with
    #    the audit trail, threat detection, Config or the baseline itself
    "lz-protect-security-baseline" = {
      description = "Deny disabling CloudTrail, GuardDuty, Security Hub, Config and baseline controls"
      targets     = { root = local.root_id }
      content = {
        Version = "2012-10-17"
        Statement = [
          {
            Sid = "ProtectDetection", Effect = "Deny", Resource = "*"
            Action = [
              "cloudtrail:StopLogging", "cloudtrail:DeleteTrail", "cloudtrail:UpdateTrail", "cloudtrail:PutEventSelectors",
              "guardduty:DeleteDetector", "guardduty:UpdateDetector", "guardduty:DisassociateFromAdministratorAccount", "guardduty:DisassociateFromMasterAccount",
              "securityhub:DisableSecurityHub", "securityhub:DisassociateFromAdministratorAccount", "securityhub:DisassociateFromMasterAccount",
              "config:DeleteConfigurationRecorder", "config:StopConfigurationRecorder", "config:PutConfigurationRecorder",
              "config:DeleteDeliveryChannel", "config:PutDeliveryChannel",
              "s3:PutAccountPublicAccessBlock", "ec2:DisableEbsEncryptionByDefault",
            ]
            Condition = { ArnNotLike = { "aws:PrincipalArn" = local.breakglass_role } }
          },
          {
            Sid       = "ProtectBaselineRoles", Effect = "Deny", Resource = local.baseline_roles
            Action    = ["iam:DeleteRole", "iam:UpdateAssumeRolePolicy", "iam:AttachRolePolicy", "iam:DetachRolePolicy", "iam:PutRolePolicy", "iam:DeleteRolePolicy"]
            Condition = { ArnNotLike = { "aws:PrincipalArn" = local.breakglass_role } }
          },
        ]
      }
    }


    # 3. Data residency + smaller attack surface: only approved regions.
    #    Global services (IAM, Organizations, billing, Route 53, CloudFront...)
    #    are exempt because they are served from us-east-1.
    "lz-region-restriction" = {
      description = "Deny regional services outside the approved regions"
      targets     = { root = local.root_id }
      content = {
        Version = "2012-10-17"
        Statement = [{
          Sid = "DenyUnapprovedRegions", Effect = "Deny", Resource = "*"
          NotAction = [
            "a4b:*", "access-analyzer:*", "account:*", "acm:*", "aws-marketplace:*", "aws-portal:*",
            "billing:*", "budgets:*", "ce:*", "cloudfront:*", "config:*", "cur:*", "directconnect:*",
            "ec2:DescribeRegions", "ec2:DescribeTransitGateways", "ec2:DescribeVpnGateways",
            "fms:*", "freetier:*", "globalaccelerator:*", "health:*", "iam:*", "kms:*",
            "networkmanager:*", "organizations:*", "pricing:*", "route53:*", "route53domains:*",
            "s3:GetAccountPublic*", "s3:ListAllMyBuckets", "s3:PutAccountPublic*",
            "shield:*", "sso:*", "sts:*", "support:*", "tag:*", "trustedadvisor:*",
            "waf:*", "waf-regional:*", "wafv2:*", "wellarchitected:*",
          ]
          Condition = { StringNotEquals = { "aws:RequestedRegion" = var.allowed_regions } }
        }]
      }
    }

    # 4. Sandbox cost cap: small instance families only
    "lz-sandbox-cost-guardrails" = {
      description = "Sandbox: only t3/t4g instances"
      targets     = { sandbox = local.ou_ids.sandbox }
      content = {
        Version = "2012-10-17"
        Statement = [{
          Sid       = "SmallInstancesOnly", Effect = "Deny", Action = "ec2:RunInstances"
          Resource  = "arn:aws:ec2:*:*:instance/*"
          Condition = { StringNotLike = { "ec2:InstanceType" = ["t3.*", "t4g.*"] } }
        }]
      }
    }
  }

  scp_attachments = merge([
    for name, scp in local.scps : {
      for target_name, target_id in scp.targets : "${name}/${target_name}" => { policy = name, target = target_id }
    }
  ]...)
}

resource "aws_organizations_policy" "scp" {
  for_each    = local.scps
  name        = each.key
  description = each.value.description
  type        = "SERVICE_CONTROL_POLICY"
  content     = jsonencode(each.value.content) # minified: SCPs are capped at 5,120 chars
}

resource "aws_organizations_policy_attachment" "scp" {
  for_each  = local.scp_attachments
  policy_id = aws_organizations_policy.scp[each.value.policy].id
  target_id = each.value.target
}
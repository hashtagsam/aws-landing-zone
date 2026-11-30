# Service control policies: the maximum permissions any principal in a member
# account can have, whatever its IAM policies say. They never apply to the
# management account, and they don't apply to AWS service-linked roles.

locals {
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
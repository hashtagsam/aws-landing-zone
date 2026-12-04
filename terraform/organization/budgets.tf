# Cost guardrails: a monthly budget per account (alerts at 80% actual and
# 100% forecast) plus anomaly detection across all member accounts.
# Budgets live in the management account, which sees the consolidated bill.

locals {
  budget_accounts = merge(
    { management = local.management_account_id },
    { for k, a in aws_organizations_account.this : k => a.id },
  )
}

resource "aws_budgets_budget" "account" {
  for_each     = local.budget_accounts
  name         = "lz-${each.key}-monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_budget_usd[each.key])
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  cost_filter {
    name   = "LinkedAccount"
    values = [each.value]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.notification_email]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.notification_email]
  }
}

# Catches spend that is unusual for its account even when under budget
# (e.g. a leaked key mining crypto). CUSTOM monitor: one per org, by account.
resource "aws_ce_anomaly_monitor" "accounts" {
  name         = "lz-member-accounts"
  monitor_type = "CUSTOM"
  monitor_specification = jsonencode({
    Dimensions = { Key = "LINKED_ACCOUNT", Values = values(local.budget_accounts) }
  })
}

resource "aws_ce_anomaly_subscription" "daily" {
  name             = "lz-anomalies-daily"
  frequency        = "DAILY"
  monitor_arn_list = [aws_ce_anomaly_monitor.accounts.arn]

  subscriber {
    type    = "EMAIL"
    address = var.notification_email
  }

  threshold_expression { # alert when an anomaly's impact is at least $5
    dimension {
      key           = "ANOMALY_TOTAL_IMPACT_ABSOLUTE"
      match_options = ["GREATER_THAN_OR_EQUAL"]
      values        = [tostring(var.anomaly_threshold_usd)]
    }
  }
}
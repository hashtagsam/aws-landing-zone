# Unit tests for plan.rego: `conftest verify -p policies/conftest`
package main

import rego.v1

change(type, address, actions, after) := {"resource_changes": [{
	"type": type,
	"address": address,
	"change": {"actions": actions, "after": after},
}]}

test_deleting_an_account_is_denied if {
	count(deny) == 1 with input as change("aws_organizations_account", "aws_organizations_account.this[\"prod\"]", ["delete"], null)
}

test_replacing_the_trail_is_denied if {
	count(deny) == 1 with input as change("aws_cloudtrail", "aws_cloudtrail.org", ["delete", "create"], {})
}

test_updating_an_account_is_allowed if {
	count(deny) == 0 with input as change("aws_organizations_account", "aws_organizations_account.this[\"prod\"]", ["update"], {})
}

test_deleting_an_unprotected_resource_is_allowed if {
	count(deny) == 0 with input as change("aws_budgets_budget", "aws_budgets_budget.account[\"prod\"]", ["delete"], null)
}
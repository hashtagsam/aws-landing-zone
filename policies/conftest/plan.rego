# Policy checks on `terraform show -json tfplan`, run in CI before any apply
# and locally with `make check STACK=...`. A plan that breaks a rule fails
# the pipeline, whatever the reviewer noticed.
package main

import rego.v1

# Resources whose deletion is irreversible or blinds the organisation.
# Changing them needs a deliberate, local, human run - never a merged PR.
protected_types := {
	"aws_organizations_organization",
	"aws_organizations_account",
	"aws_organizations_organizational_unit",
	"aws_cloudtrail",
	"aws_s3_bucket",
	"aws_kms_key",
	"aws_guardduty_organization_admin_account",
	"aws_securityhub_organization_admin_account",
	"aws_organizations_delegated_administrator",
}

deny contains msg if {
	rc := input.resource_changes[_]
	rc.type in protected_types
	"delete" in rc.change.actions
	msg := sprintf("%s would be destroyed or replaced: protected resources change only in a reviewed, manual run", [rc.address])
}
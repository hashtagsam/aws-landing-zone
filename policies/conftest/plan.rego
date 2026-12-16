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


# Detaching a guardrail silently widens every account under it
deny contains msg if {
	rc := input.resource_changes[_]
	rc.type == "aws_organizations_policy_attachment"
	"delete" in rc.change.actions
	msg := sprintf("%s would detach an SCP", [rc.address])
}

# SCPs are capped at 5,120 characters; catch it at plan time, not apply time
deny contains msg if {
	rc := input.resource_changes[_]
	rc.type == "aws_organizations_policy"
	content := rc.change.after.content
	is_string(content)
	count(content) > 5120
	msg := sprintf("%s is %d characters; the SCP limit is 5120", [rc.address, count(content)])
}

# Long sessions make stolen SSO tokens valuable: max 4 hours, admin max 1 hour
max_session_hours(name) := 1 if name == "AdministratorAccess"

max_session_hours(name) := 4 if name != "AdministratorAccess"

deny contains msg if {
	rc := input.resource_changes[_]
	rc.type == "aws_ssoadmin_permission_set"
	rc.change.after != null
	after := rc.change.after
	hours := session_hours(after.session_duration)
	hours > max_session_hours(after.name)
	msg := sprintf("%s: session %s exceeds %d hour(s)", [rc.address, after.session_duration, max_session_hours(after.name)])
}

session_hours(d) := to_number(m[1]) if {
	m := regex.find_all_string_submatch_n(`^PT(\d+)H$`, d, 1)[0]
}

# Anything else (minutes, days, missing) is rejected outright
deny contains msg if {
	rc := input.resource_changes[_]
	rc.type == "aws_ssoadmin_permission_set"
	rc.change.after != null
	not regex.match(`^PT\d+H$`, object.get(rc.change.after, "session_duration", ""))
	msg := sprintf("%s: session_duration must be whole hours, e.g. PT1H", [rc.address])
}
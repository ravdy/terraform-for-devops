# Company rules for every plan. Conftest reads them:
#   terraform show -json dev.tfplan > plan.json
#   conftest test plan.json --policy ../policy
package main

import rego.v1

required_tags := {"Project", "Environment", "ManagedBy"}

# Everything that this plan creates or changes.
changes contains change if {
	some change in input.resource_changes
	some action in change.change.actions
	action in {"create", "update"}
}

# Rule 1: no database may have a public address.
deny contains message if {
	some change in changes
	change.type == "aws_db_instance"
	change.change.after.publicly_accessible == true
	message := sprintf("%s: a database must not be public", [change.address])
}

# Rule 2: every resource that can have tags needs the required ones.
deny contains message if {
	some change in changes
	tags := change.change.after.tags_all
	is_object(tags)
	missing := required_tags - object.keys(tags)
	count(missing) > 0
	message := sprintf("%s: missing tags %s", [change.address, concat(", ", sort(missing))])
}

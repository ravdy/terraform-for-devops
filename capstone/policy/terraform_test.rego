package main

import rego.v1

good_tags := {"Project": "tfcourse", "Environment": "dev", "ManagedBy": "terraform"}

plan(type, after) := {"resource_changes": [{
	"address": sprintf("%s.test", [type]),
	"type": type,
	"change": {"actions": ["create"], "after": after},
}]}

test_private_database_is_allowed if {
	count(deny) == 0 with input as plan("aws_db_instance", {"publicly_accessible": false, "tags_all": good_tags})
}

test_public_database_is_refused if {
	"aws_db_instance.test: a database must not be public" in deny with input as plan("aws_db_instance", {"publicly_accessible": true, "tags_all": good_tags})
}

test_missing_tag_is_refused if {
	"aws_sqs_queue.test: missing tags Environment" in deny with input as plan("aws_sqs_queue", {"tags_all": {"Project": "tfcourse", "ManagedBy": "terraform"}})
}

test_resource_without_tags_is_ignored if {
	count(deny) == 0 with input as plan("aws_route", {"destination_cidr_block": "0.0.0.0/0"})
}

# Solution · release 2

1. Keep the generated AMI and /32 viewer. Set launch to true in the existing private terraform.tfvars. Replace only the heading text release 1 with release 2 in start.sh.tftpl. Keep the template variable for the environment.
2. Run the four mock checks from the repository root. In aws/shop review a saved plan. The change in rendered user data replaces aws_instance.web[0]. Stop if another resource would be deleted. A single-server deployment has downtime. Obtain the new URL after apply.
3. Confirm the response contains shop-dev | release 2 and a follow-up plan reports no changes. Restore release 1, repeat the review and verify the restored page. For final teardown follow CLEANUP.md from the repository root.

## Additional challenge

To pass a new input into the template, add a variable in aws/shop/main.tf.

```hcl
variable "release" {
  type    = string
  default = "1"
  validation {
    condition     = contains(["1", "2"], var.release)
    error_message = "Choose release 1 or 2."
  }
}
```

Extend the templatefile argument map to `{ name = var.name, release = var.release }` and use `release ${release}` in the heading. Run terraform fmt and terraform plan -var=release=3. Expect a validation failure. Set release in the private input file for a persistent choice. Recheck the plan before deployment.

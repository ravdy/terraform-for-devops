[← Module 11](11-safe-data.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 13 →](13-team.md)

# Module 12: Advanced patterns

You solve problems that come up in every large project: values that nobody knows yet, two Regions, and one map that drives everything.

**Code:** [labs/12-two-steps](../labs/12-two-steps), [labs/12-two-regions](../labs/12-two-regions), [edge](../capstone/edge) and [domain](../capstone/domain) · **Cost:** almost nothing for lectures 12.1, 12.2 and 12.4. About $0.36 an hour for 12.3 and from 12.5 on, while `infra` and `platform` are running.

**You don't need a domain name.** You reach the store through the address of its AWS load balancer. Do you have a domain and want your own address with HTTPS? Then follow the optional page [Your own domain](optional-domain.md) after lecture 12.4.

**Lectures**

- [12.1 Apply in two steps](#121-apply-in-two-steps)
- [12.2 Values known only after apply](#122-values-known-only-after-apply)
- [12.3 Resources that only wait](#123-resources-that-only-wait)
- [12.4 Work in two Regions](#124-work-in-two-regions)
- [12.5 One map, many sites](#125-one-map-many-sites)
- [12.6 Blocks from a list](#126-blocks-from-a-list)
- [12.7 Flatten nested data](#127-flatten-nested-data)
- [12.8 Recap and practice](#128-recap-and-practice)

## 12.1 Apply in two steps

**New term: -target.** An option that limits Terraform to one resource and what it depends on.

A supplier sends you a price list, and your project needs it. But the supplier uploads it to your bucket, and your project creates the bucket. So the bucket has to come first, then a person does something, and then comes the rest. Nobody can do this in a single step.

It is like a passport for a new address: first you move, then you can apply.

The project is small. From [labs/12-two-steps](../labs/12-two-steps/main.tf):

```hcl
# A supplier uploads this file. Until then, reading it fails.
data "aws_s3_object" "prices" {
  bucket = aws_s3_bucket.inbox.bucket
  key    = "prices.csv"
}
```

**Step 1. Create only the bucket**

```bash
cd labs/12-two-steps    # from the top of the repository
terraform init
terraform apply -target=aws_s3_bucket.inbox      # 1 to add
```

Terraform warns you that the result may be incomplete. That is right, and it is what we want here.

**Step 2. Be impatient.** Run a full plan before the file is there:

```bash
terraform plan
```

It fails, because it can't read `prices.csv`.

**Step 3. Play the supplier,** and upload the file:

```bash
echo "running shoes,60" > prices.csv
aws s3 cp prices.csv "s3://$(terraform output -raw inbox)/prices.csv" --region us-east-1
```

If `output` says that there are no outputs yet, find the bucket's name with `terraform state show aws_s3_bucket.inbox`.

**Step 4. Now the full apply**

```bash
terraform apply         # 1 to add
```

**When is `-target` right?**

| Good reason | Bad habit |
|---|---|
| Something outside Terraform has to happen in between | The full plan shows changes you don't understand |
| You repair one broken resource in an emergency | The full plan is slow. Split the project instead. |

**Always run a full plan afterwards.** Otherwise your code and AWS drift apart, and nobody notices.

Clean up with `terraform destroy`, and delete `prices.csv`.

**Another example** is a domain name. You create the DNS zone, enter its name servers where you bought the domain, and only then continue. See [Your own domain](optional-domain.md).

**Read more:** [Resource targeting](https://developer.hashicorp.com/terraform/cli/commands/plan) · [aws_s3_object data source](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/s3_object)

## 12.2 Values known only after apply

**New term: unknown value.** A value that Terraform can't know during the plan, because AWS hasn't made it yet.

You want to loop over something that doesn't exist yet. How can Terraform plan that? You will meet this question often, and it has a simple rule.

You can address an envelope before you know what goes inside. **The key is the address, so Terraform needs it now. The value is what goes inside, and that can wait.**

**See it fail.** This needs no AWS account. Create `practice/12-unknown/main.tf`:

```hcl
resource "terraform_data" "server" {
  input = "web"
}

resource "terraform_data" "copy" {
  for_each = toset([terraform_data.server.id])
}
```

```bash
terraform init
terraform plan
```

```text
Error: Invalid for_each argument
```

The ID doesn't exist yet, so Terraform can't say what the copy is called. Now use a map with a key of your own, and the ID as the value:

```hcl
  for_each = { web = terraform_data.server.id }
```

Plan again, and it works. **The rule: names you wrote are keys, and IDs from AWS are values.**

**A real example.** To get a certificate for HTTPS, you prove that a domain is yours. AWS gives you a secret record, and you publish it. From [domain/main.tf](../capstone/domain/main.tf):

```hcl
resource "aws_route53_record" "validation" {
  for_each = {
    for o in aws_acm_certificate.this.domain_validation_options : o.domain_name => o
    if !startswith(o.domain_name, "*.") # the wildcard needs the same record
  }

  zone_id = aws_route53_zone.this.zone_id
  name    = each.value.resource_record_name
  type    = each.value.resource_record_type
  records = [each.value.resource_record_value]
  ttl     = 60
}
```

The key is `o.domain_name`. You wrote it yourself, so it is known. The name and value of the record come from AWS, so they are unknown, and that is fine.

**Look at its plan.** You can do this without owning a domain, because a plan creates nothing. If you haven't entered your state bucket yet, do that first, as in [lecture 8.1](08-environments-and-quality.md#81-dev-and-prod-from-the-same-code).

```bash
cd capstone/domain      # from the top of the repository
terraform init -backend-config=envs/dev.backend.hcl
terraform plan -var="domain_name=dev.example.com"      # 4 to add. Don't apply.
```

```text
  # aws_route53_record.validation["dev.example.com"] will be created
      + name    = (known after apply)
```

The address in the first line is complete. Only the inside is unknown.

**Read more:** [for_each limitations](https://developer.hashicorp.com/terraform/language/meta-arguments/for_each) · [aws_acm_certificate](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate)

## 12.3 Resources that only wait

**New terms**

- **Waiter resource:** a resource that creates nothing, and is done when something else is ready.
- **timeouts block:** says how long Terraform waits.

AWS often says "done" before something is ready. If the next step starts too early, it fails. Somebody has to wait at the oven and call when the bread is ready.

**Some resources can wait by themselves.** You used one in lecture 10.7. The Ingress is created in a second, but its load balancer needs a few minutes. From [platform/app.tf](../capstone/platform/app.tf):

```hcl
  # Done only when the load balancer has an address.
  wait_for_load_balancer = true

  timeouts {
    create = "15m"
  }
```

- Without the wait, the output `store_url` would have no address to show.
- `timeouts` gives up after 15 minutes, so a broken setup doesn't hang forever. Many slow resources have this block, such as databases and clusters. Their documentation lists the default.

**Watch it wait.** `infra` and `platform` must be running. The store is offline for a few minutes, and gets a new address:

```bash
cd capstone/platform    # from the top of the repository
terraform apply -var-file=envs/dev.tfvars -replace=kubernetes_ingress_v1.store
```

```text
kubernetes_ingress_v1.store: Still creating...
```

**Other resources do nothing but wait.** AWS needs a few minutes to check a new certificate. From [domain/main.tf](../capstone/domain/main.tf):

```hcl
# Creates nothing. It waits until the certificate is issued.
resource "aws_acm_certificate_validation" "this" {
  provider = aws.us_east_1

  certificate_arn         = aws_acm_certificate.this.arn
  validation_record_fqdns = [for r in aws_route53_record.validation : r.fqdn]

  timeouts {
    create = "45m"
  }
}
```

You learn about the `provider` line in the next lecture. **Use the ARN from the waiter,** not from the certificate. Then everything that follows waits too. You see this one run if you set up [your own domain](optional-domain.md).

**Need a wait that no resource offers?** Don't reach for a fixed sleep. Look for a waiter in the provider first, because it knows when the thing is really ready. Only if there is none, use `time_sleep`, and write down why. Our module [pod-identity](../capstone/modules/pod-identity/main.tf) has one.

**Read more:** [kubernetes_ingress_v1](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/ingress_v1) · [aws_acm_certificate_validation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate_validation) · [Timeouts](https://developer.hashicorp.com/terraform/language/resources/configure)

## 12.4 Work in two Regions

**New term: provider alias.** A second configuration of the same provider, with a name.

Your company works in us-east-1, but wants a copy of its reports in Ireland. One project, two Regions. How do you say which resource goes where?

Think of two phones, one for each country. Before you call, you choose one.

From [labs/12-two-regions](../labs/12-two-regions/main.tf):

```hcl
# The default. Everything uses it, unless you say something else.
provider "aws" {
  region = "us-east-1"
}

# The second one has a name.
provider "aws" {
  alias  = "ireland"
  region = "eu-west-1"
}
```

**A resource** that needs the second one says so:

```hcl
resource "aws_s3_bucket" "reports_copy" {
  provider = aws.ireland

  bucket_prefix = "tfcourse-reports-copy-"
}
```

**For a whole module,** hand the provider over with `providers`:

```hcl
module "logs_in_ireland" {
  source = "../../capstone/modules/s3-bucket"

  providers = {
    aws = aws.ireland
  }

  name_prefix = "tfcourse-logs-"
}
```

**Try it**

```bash
cd labs/12-two-regions  # from the top of the repository
terraform init
terraform apply         # 6 to add
terraform output regions
terraform destroy
```

You see `us-east-1` for one bucket, and `eu-west-1` for the other.

**Where you need it at work:** a second AWS account, a backup in another Region, or a service that insists on one Region. CloudFront, for example, accepts certificates only from us-east-1, wherever your servers are. That is why [domain/main.tf](../capstone/domain/main.tf) has an alias too.

**Good to know:** for a single resource in another Region, version 6 of the AWS provider also has a shorter way. Most resources accept `region = "eu-west-1"` directly. For another account you still need an alias.

**Read more:** [Provider alias](https://developer.hashicorp.com/terraform/language/block/provider) · [Providers in modules](https://developer.hashicorp.com/terraform/language/modules/develop/providers)

## 12.5 One map, many sites

**New term: map of objects.** A map in which every item has several settings.

We have two sites: the store for customers, and a page for staff. Each needs a CloudFront distribution, alarms, and with a domain also DNS records. A third one comes next month. If you write this once per site, you have the same code three times.

Instead you write a short list of what is different, like a menu. Everything else follows from it. From [edge/cdn.tf](../capstone/edge/cdn.tf):

```hcl
  sites = {
    store = {
      origin = local.platform.store_load_balancer
      alarms = { "5xxErrorRate" = 5, "4xxErrorRate" = 50 } # percent of requests
    }
    web = {
      origin = local.infra.web_load_balancer.dns_name
      alarms = { "5xxErrorRate" = 5 }
    }
  }
```

**The resources use the map.** The key becomes the name, and the value has the settings:

```hcl
resource "aws_cloudfront_distribution" "site" {
  for_each = local.sites

  enabled         = true
  is_ipv6_enabled = true
  comment         = "${local.name} ${each.key}"
```

The output follows it too. From [edge/outputs.tf](../capstone/edge/outputs.tf):

```hcl
  value = {
    for k, d in aws_cloudfront_distribution.site :
    k => local.use_domain ? "https://${k}.${var.domain_name}" : "https://${d.domain_name}"
  }
```

CloudFront is a network of servers around the world. It keeps copies of your pages close to your visitors. Orders, under `/api/*`, are never kept.

**Deploy it.** `infra` and `platform` must be running. Set `alert_email` in `capstone/edge/envs/dev.tfvars`, then:

```bash
cd capstone/edge        # from the top of the repository
terraform init -backend-config=envs/dev.backend.hcl
terraform apply -var-file=envs/dev.tfvars      # 12 to add
terraform output urls
```

This takes a few minutes. Open both addresses. They end in `cloudfront.net`, and CloudFront gives you HTTPS for them, with no domain and no extra work. The addresses of the load balancers still work too, over plain HTTP.

If you see an error page at first, wait a few minutes and try again.

You also get an email from AWS. Click its link, because you need it in lecture 12.7.

**See the copies work.** Use the `store` address from the output. Run the last line twice. First `x-cache` says `Miss`, then `Hit`:

```bash
STORE=https://YOUR_ADDRESS.cloudfront.net
curl -sI "$STORE" | grep -i x-cache
```

**After you change a page,** visitors may see the old copy for up to a day. Clear it:

```bash
terraform output distribution_ids
aws cloudfront create-invalidation --distribution-id DISTRIBUTION_ID --paths "/*"
```

**Keep the map about differences.** If every site has the same setting, it belongs in the resource and not in the map.

**Read more:** [for_each](https://developer.hashicorp.com/terraform/language/meta-arguments/for_each) · [aws_cloudfront_distribution](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudfront_distribution)

## 12.6 Blocks from a list

**New term: iterator.** Your own name for the current item of a dynamic block.

A web application firewall reads every request, and blocks known attacks. AWS writes the rules in groups, and we use four of them. Each group is a nested block with the same fifteen lines, and each needs a number that says when it is its turn.

You know dynamic blocks from lecture 6.4. There we used one to switch a block on or off. Now we repeat it. From [edge/waf.tf](../capstone/edge/waf.tf):

```hcl
  waf_rule_groups = [
    "AWSManagedRulesAmazonIpReputationList",
    "AWSManagedRulesCommonRuleSet",
    "AWSManagedRulesKnownBadInputsRuleSet",
    "AWSManagedRulesSQLiRuleSet",
  ]
```

```hcl
  dynamic "rule" {
    for_each = local.waf_rule_groups
    iterator = group

    content {
      name     = group.value
      priority = group.key
```

- Without `iterator`, you would write `rule.value`. `group.value` says what it is.
- In a list, the key is the position: 0, 1, 2 and 3. So the order in the list is the order of the rules.

**Why a list and not a set?** A set has no order. Here the order matters, so it has to be a list.

**Test it, on your own site only.** This sends a harmless example of an attack:

```bash
STORE=https://YOUR_ADDRESS.cloudfront.net
curl -s -o /dev/null -w "%{http_code}\n" -G "$STORE/" \
  --data-urlencode "q=<script>alert(1)</script>"
```

You should see `403`, which means forbidden.

**Know the gap.** The firewall sits at CloudFront. Whoever uses the address of the load balancer directly goes around it. For a course that is fine. For a real site you close this way, with the setting `cloudfront_only`. It needs a domain, because CloudFront should then talk to the load balancer over HTTPS. See [Your own domain](optional-domain.md#step-6-close-the-way-around-the-firewall).

**Read more:** [Dynamic blocks](https://developer.hashicorp.com/terraform/language/expressions/dynamic-blocks) · [aws_wafv2_web_acl](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/wafv2_web_acl)

## 12.7 Flatten nested data

**New term: flatten.** A function that turns lists inside a list into one simple list.

Each site has its own alarms: the store has two, and the staff page has one. That reads well in the map. But `for_each` wants one item for each alarm, and here the alarms are inside the sites. Like tools in drawers in a cupboard: to count them, you first lay them all on one table.

**Try it small.** No AWS account is needed:

```bash
terraform console
```

```text
> flatten([["a", "b"], ["c"]])
[
  "a",
  "b",
  "c",
]
```

**Now for real,** from [edge/monitoring.tf](../capstone/edge/monitoring.tf):

```hcl
  site_alarms = flatten([
    for site, settings in local.sites : [
      for metric, limit in settings.alarms : {
        key    = "${site}-${metric}"
        site   = site
        metric = metric
        limit  = limit
      }
    ]
  ])
```

Read it from the outside in: for each site, and for each of its alarms, make one object. That gives a list of lists, and `flatten` lays them on the table.

`for_each` needs a map, so the last step gives each item a key:

```hcl
  alarms = merge(local.other_alarms, {
    for a in local.site_alarms : a.key => {
```

**This pattern comes back everywhere:** users in groups, rules in security groups, subnets in networks. Learn its three steps: two loops, `flatten`, and a map with a combined key.

**See the result**

```bash
aws cloudwatch describe-alarms --alarm-name-prefix tfcourse-dev --region us-east-1 \
  --query "MetricAlarms[].[AlarmName,StateValue]" --output table
```

The dashboard uses the same map. In the CloudWatch console, choose **Dashboards**, then `tfcourse-dev`.

**Set one off on purpose.** You need to have confirmed the email from lecture 12.5:

```bash
aws cloudwatch set-alarm-state \
  --alarm-name tfcourse-dev-store-5xxErrorRate \
  --state-value ALARM \
  --state-reason "Testing the alert" \
  --region us-east-1
```

You get one email now, and a second one that says OK after CloudWatch has looked at the real numbers.

**Read more:** [flatten](https://developer.hashicorp.com/terraform/language/functions/flatten) · [aws_cloudwatch_metric_alarm](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_metric_alarm)

## 12.8 Recap and practice

**What you learned**

| Problem | Answer |
|---|---|
| Something outside Terraform must happen first | `-target`, then a full plan |
| Values that nobody knows yet | Your own names as keys, and unknown values inside |
| Something needs time | A waiter resource, and `timeouts` |
| Two Regions or accounts | A provider alias |
| Many similar things | A map of objects |
| Repeated blocks in a fixed order | A dynamic block over a list |
| Lists inside lists | `flatten` |

**Your turn.** Add a third site with an alarm, and change only the map:

1. In `capstone/edge/cdn.tf`, add a site called `admin`. It uses the same load balancer as `web`, and has an alarm at 5% for `5xxErrorRate`.
2. Predict: how many resources are added? Name them.
3. Plan, and compare. Then apply, and open the new address from `terraform output urls`.
4. Remove the site again, and apply.

<details>
<summary>Compare your answer</summary>

```hcl
    admin = {
      origin = local.infra.web_load_balancer.dns_name
      alarms = { "5xxErrorRate" = 5 }
    }
```

2 to add: the distribution and one alarm. 1 to change: the dashboard. With your own domain it is 4 to add, because two DNS records come with it.

</details>

**If you are stopping here,** destroy `edge`, then `platform`, then `infra`. The commands are in [lecture 14.2](14-finish.md#142-clean-up-and-next-steps).

**Next:** in module 13 you run all of this in a team.

---

[← Module 11](11-safe-data.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 13 →](13-team.md)

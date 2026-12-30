[← Module 11](11-safe-data.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 13 →](13-team.md)

# Module 12: Advanced patterns

You solve problems that come up in every large project: values that nobody knows yet, two Regions, and one map that drives everything.

**Code:** [domain](../capstone/domain), [edge](../capstone/edge), [infra](../capstone/infra) and [platform](../capstone/platform) · **Cost:** about $0.36 an hour, plus $0.50 a month for the DNS zone and the price of a domain name

**Before you start:** you need a domain name that you own. The examples use `dev.example.com`. **Use your own domain wherever you see it.** From lecture 12.4 on, `infra` and `platform` must be running too.

No domain? You can still read along, and do lecture 12.7 and the practice in the console.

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

We want an address such as `store.dev.example.com`, and a certificate for it. The certificate is given out only if the domain really points to your DNS zone. You have to enter that at the company where you bought the domain. And you can do it only after the zone exists. So nobody can do this in a single step.

It is like a passport for a new address: first you move, then you can apply.

**Step 1.** Enter your domain in `capstone/domain/envs/dev.tfvars`. If you haven't entered your state bucket yet, do that first, as in [lecture 8.1](08-environments-and-quality.md#81-dev-and-prod-from-the-same-code).

```hcl
domain_name = "dev.example.com"
```

**Step 2. Create only the zone**

```bash
cd capstone/domain      # from the top of the repository
terraform init -backend-config=envs/dev.backend.hcl
terraform apply -var-file=envs/dev.tfvars -target=aws_route53_zone.this      # 1 to add
terraform output name_servers
```

Terraform warns you that the result may be incomplete. That is right, and it is what we want here.

**Step 3. Enter the four name servers** where you manage the domain:

- For a main domain, such as `example.com`, replace its name servers.
- For a part of one, such as `dev.example.com`, add a record of type **NS** for `dev` with all four values.

**Step 4. Wait** until this shows the four AWS servers. It can take minutes, or sometimes a day:

```bash
dig +short NS dev.example.com
```

On Windows without `dig`, use `nslookup -type=NS dev.example.com`.

**When is `-target` right?**

| Good reason | Bad habit |
|---|---|
| Something outside Terraform has to happen in between | The full plan shows changes you don't understand |
| You repair one broken resource in an emergency | The full plan is slow. Split the project instead. |

**Always run a full plan afterwards.** Otherwise your code and AWS drift apart, and nobody notices.

This project has its own state, because you destroy the rest often and should keep the zone. A new zone gets new name servers, and you would have to enter them again.

**Read more:** [Resource targeting](https://developer.hashicorp.com/terraform/cli/commands/plan) · [aws_route53_zone](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_zone)

## 12.2 Values known only after apply

**New term: unknown value.** A value that Terraform can't know during the plan, because AWS hasn't made it yet.

To prove that the domain is yours, AWS gives you a secret record to publish. How do you loop over a record that doesn't exist yet? You will meet this question often, and it has a simple rule.

You can address an envelope before you know what goes inside. **The key is the address, so Terraform needs it now. The value is what goes inside, and that can wait.**

From [domain/main.tf](../capstone/domain/main.tf):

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

**Look at the plan.** Don't apply yet:

```bash
cd capstone/domain      # from the top of the repository
terraform plan -var-file=envs/dev.tfvars      # 3 to add
```

```text
  # aws_route53_record.validation["dev.example.com"] will be created
      + name    = (known after apply)
```

The address in the first line is complete. Only the inside is unknown.

**See it fail.** Create `practice/12-unknown/main.tf`:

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

**Read more:** [for_each limitations](https://developer.hashicorp.com/terraform/language/meta-arguments/for_each) · [aws_acm_certificate](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate)

## 12.3 Resources that only wait

**New terms**

- **Waiter resource:** a resource that creates nothing, and is done when something else is ready.
- **timeouts block:** says how long Terraform waits.

The record is published. Now AWS checks it, and that takes a few minutes. If CloudFront asks for the certificate too early, it gets an error. Somebody has to wait at the oven and call when the bread is ready.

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

You learn about the `provider` line in the next lecture.

- **Use the ARN from the waiter,** not from the certificate. Then everything that follows waits too. Our output does that: `aws_acm_certificate_validation.this.certificate_arn`.
- `timeouts` gives it 45 minutes. Many slow resources have this block, such as databases and clusters. Their documentation lists the default.

**Watch it wait**

```bash
cd capstone/domain      # from the top of the repository
terraform apply -var-file=envs/dev.tfvars      # 3 to add
```

```text
aws_acm_certificate_validation.this: Still creating...
```

It usually takes a few minutes. If it waits much longer, stop it with Ctrl+C, check the name servers from lecture 12.1 with `dig`, and apply again. Terraform carries on where it stopped.

Leave the record where it is. AWS uses it to renew the certificate.

**Need a wait that no resource offers?** Don't reach for a fixed sleep. Look for a waiter in the provider first, because it knows when the thing is really ready.

**Read more:** [aws_acm_certificate_validation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate_validation) · [Timeouts](https://developer.hashicorp.com/terraform/language/resources/configure)

## 12.4 Work in two Regions

**New term: provider alias.** A second configuration of the same provider, with a name.

Your servers can be anywhere, for example in Ireland. But CloudFront accepts certificates only from us-east-1. One project, two Regions. How do you say which resource goes where?

Think of two phones, one for each country. Before you call, you choose one.

From [domain/main.tf](../capstone/domain/main.tf):

```hcl
provider "aws" {
  region = var.region
```

```hcl
# CloudFront only accepts certificates from us-east-1.
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
```

The first one has no alias, so it is the default. A resource that needs the other one says so:

```hcl
resource "aws_acm_certificate" "this" {
  provider = aws.us_east_1
```

**A second certificate** for the load balancers is created only if they are in another Region:

```hcl
resource "aws_acm_certificate" "regional" {
  count = var.region == "us-east-1" ? 0 : 1
```

**For a whole module,** hand the provider over with `providers`:

```hcl
module "logs_in_ireland" {
  source = "../modules/s3-bucket"

  providers = {
    aws = aws.ireland
  }

  name_prefix = "tfcourse-logs-"
}
```

**See it in a plan.** Nothing is created:

```bash
cd capstone/domain      # from the top of the repository
terraform plan -var-file=envs/dev.tfvars -var="region=eu-west-1"
```

A second certificate and its waiter appear.

**Other uses:** a second AWS account, or a backup in another Region. For a single resource in another Region, version 6 of the AWS provider also has a shorter way: most resources accept `region = "us-east-1"` directly. For another account you still need an alias.

**Now use the certificate.** The other layers look it up with a data source, but only when you set a domain. Add this line to `envs/dev.tfvars` in **both** `capstone/infra` and `capstone/platform`:

```hcl
domain_name = "dev.example.com"
```

Apply infra first, then platform:

```bash
cd capstone/infra       # from the top of the repository
terraform apply -var-file=envs/dev.tfvars
cd ../platform
terraform apply -var-file=envs/dev.tfvars
```

`infra` shows a warning from its check, because `web.dev.example.com` doesn't exist yet. You create it in the next lecture. Test the certificate already now, in `capstone/platform`:

```bash
LB=$(terraform output -raw store_load_balancer)
curl -I --connect-to "::$LB:443" https://store.dev.example.com      # HTTP/2 200
```

> The edge layer in this course works with `infra` and `platform` in us-east-1 only.

**Read more:** [Provider alias](https://developer.hashicorp.com/terraform/language/block/provider) · [Providers in modules](https://developer.hashicorp.com/terraform/language/modules/develop/providers)

## 12.5 One map, many sites

**New term: map of objects.** A map in which every item has several settings.

We have two sites: the store for customers, and a page for staff. Each needs a CloudFront distribution and two DNS records. A third one comes next month. If you write this once per site, you have the same code three times.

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

**Three resources use the same map.** The key becomes the name, and the value has the settings:

```hcl
resource "aws_route53_record" "origin" {
  for_each = local.sites

  zone_id = data.aws_route53_zone.this.zone_id
  name    = "${each.key}-origin.${var.domain_name}"
  type    = "CNAME"
  records = [each.value.origin]
  ttl     = 60
}
```

```hcl
resource "aws_cloudfront_distribution" "site" {
  for_each = local.sites

  enabled         = true
  is_ipv6_enabled = true
  comment         = "${local.name} ${each.key}"
  aliases         = ["${each.key}.${var.domain_name}"]
```

CloudFront is a network of servers around the world. It keeps copies of your pages close to your visitors. Orders, under `/api/*`, are never kept.

**Deploy it.** Set `domain_name` and `alert_email` in `capstone/edge/envs/dev.tfvars`, then:

```bash
cd capstone/edge        # from the top of the repository
terraform init -backend-config=envs/dev.backend.hcl
terraform apply -var-file=envs/dev.tfvars      # 16 to add
terraform output urls
```

This takes a few minutes. Open both addresses. You also get an email from AWS. Click its link, because you need it in lecture 12.7.

**See the copies work.** Run this twice. First `x-cache` says `Miss`, then `Hit`:

```bash
curl -sI https://store.dev.example.com | grep -i x-cache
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
curl -s -o /dev/null -w "%{http_code}\n" -G https://store.dev.example.com/ \
  --data-urlencode "q=<script>alert(1)</script>"
```

You should see `403`, which means forbidden.

**Close the way around it.** The load balancers still have public addresses of their own. Add this line to `envs/dev.tfvars` in **both** `capstone/infra` and `capstone/platform`:

```hcl
cloudfront_only = true
```

```bash
cd capstone/infra       # from the top of the repository
terraform apply -var-file=envs/dev.tfvars
cd ../platform
terraform apply -var-file=envs/dev.tfvars
```

Now they accept traffic only from CloudFront's addresses. All CloudFront customers share those, so a secret header would be stricter still.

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
3. Plan, and compare. Then apply, and open `https://admin.dev.example.com`.
4. Remove the site again, and apply.

<details>
<summary>Compare your answer</summary>

```hcl
    admin = {
      origin = local.infra.web_load_balancer.dns_name
      alarms = { "5xxErrorRate" = 5 }
    }
```

4 to add: the distribution, two DNS records and one alarm. 1 to change: the dashboard. The certificate already covers the new name, because it is for `*.dev.example.com`.

</details>

**If you are stopping here,** destroy `edge`, then `platform`, then `infra`, and keep `domain`. The commands are in [lecture 14.2](14-finish.md#142-clean-up-and-next-steps).

**Next:** in module 13 you run all of this in a team.

---

[← Module 11](11-safe-data.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 13 →](13-team.md)

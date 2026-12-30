[← Module 11](11-database-secrets-images.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 13 →](13-capstone.md)

# Module 12: Domain, security and monitoring

You give the app a domain name, HTTPS, caching, a firewall and alerts.

**Code:** [domain](../capstone/domain), [edge](../capstone/edge), [infra](../capstone/infra) and [platform](../capstone/platform) · **Cost:** $0.50 a month for the DNS zone, plus the domain name and small usage charges

**Before you start:** you need a domain name, and `infra` and `platform` must be running. The examples use `dev.example.com`. **Use your own domain wherever you see it.**

**Lectures**

- [12.1 Give the app a real name](#121-give-the-app-a-real-name)
- [12.2 Get a free certificate](#122-get-a-free-certificate)
- [12.3 Turn on HTTPS](#123-turn-on-https)
- [12.4 Serve users faster](#124-serve-users-faster)
- [12.5 Block common attacks](#125-block-common-attacks)
- [12.6 See what is happening](#126-see-what-is-happening)
- [12.7 Get told when it breaks](#127-get-told-when-it-breaks)

## 12.1 Give the app a real name

**New idea: hosted zone.** The DNS records for your domain.

DNS turns a name into an address. On AWS, the DNS service is Route 53. From [domain/main.tf](../capstone/domain/main.tf):

```hcl
resource "aws_route53_zone" "this" {
  name = var.domain_name
}
```

This is in its own small project, because you destroy the rest often and should keep this. A new zone gets new name servers, and you would have to set them up again.

**Step 1.** Enter your domain in `capstone/domain/envs/dev.tfvars`:

```hcl
domain_name = "dev.example.com"
```

**Step 2.** Create the zone only:

```bash
cd capstone/domain      # from the top of the repository
terraform init -backend-config=envs/dev.backend.hcl
terraform apply -var-file=envs/dev.tfvars -target=aws_route53_zone.this
terraform output name_servers
```

`-target` applies one resource. Terraform warns about it, because it is for special cases. This is one, as the rest can't finish until the next step is done.

**Step 3.** Enter the four name servers where you manage the domain:

- For a main domain, such as `example.com`, replace its name servers.
- For a part of one, such as `dev.example.com`, add a record of type **NS** for `dev` with all four values.

**Step 4.** Wait until this shows the four AWS servers. It can take minutes, or sometimes a day.

```bash
dig +short NS dev.example.com
```

On Windows without `dig`, use `nslookup -type=NS dev.example.com`.

**Read more:** [aws_route53_zone](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_zone) · [Resource targeting](https://developer.hashicorp.com/terraform/cli/commands/plan)

## 12.2 Get a free certificate

**New idea: DNS validation.** Proving that you own a domain.

AWS Certificate Manager (ACM) gives you a free certificate once you put a record that it chooses in your DNS.

```hcl
resource "aws_acm_certificate" "this" {
  domain_name               = var.domain_name
  subject_alternative_names = ["*.${var.domain_name}"]
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}
```

The `*` covers any name one level below the domain, such as `store.dev.example.com`.

Terraform takes the record from the certificate and puts it in the zone:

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

# Creates nothing. It waits until the certificate is issued.
resource "aws_acm_certificate_validation" "this" {
  certificate_arn         = aws_acm_certificate.this.arn
  validation_record_fqdns = [for r in aws_route53_record.validation : r.fqdn]
}
```

```bash
cd capstone/domain      # from the top of the repository
terraform apply -var-file=envs/dev.tfvars      # 3 to add
```

It usually takes a few minutes. If it waits much longer, stop it with Ctrl+C, check the name servers with `dig`, and apply again.

Leave the validation record where it is. ACM uses it to renew the certificate.

**Read more:** [aws_acm_certificate](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate) · [aws_acm_certificate_validation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate_validation) · [DNS validation](https://docs.aws.amazon.com/acm/latest/userguide/dns-validation.html)

## 12.3 Turn on HTTPS

**New idea: TLS termination.** Where encrypted traffic is decrypted.

The browser sends encrypted traffic to the load balancer. There it is decrypted, and it travels on to the servers inside the private network. So there is one certificate in one place.

`infra` and `platform` look the certificate up, but only when you set a domain:

```hcl
data "aws_acm_certificate" "this" {
  count = var.domain_name == null ? 0 : 1

  domain      = var.domain_name
  statuses    = ["ISSUED"]
  most_recent = true
}
```

The Kubernetes load balancer gets its settings from annotations in [https.tf](../capstone/platform/https.tf):

```hcl
      "alb.ingress.kubernetes.io/listen-ports" = jsonencode([{ HTTP = 80 }, { HTTPS = 443 }])
      "alb.ingress.kubernetes.io/ssl-redirect" = "443"
```

**Switch it on.** Add this line to `envs/dev.tfvars` in **both** `capstone/infra` and `capstone/platform`:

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

infra shows a warning from its check, because `web.dev.example.com` doesn't exist yet. You create it in the next lecture.

**Test it before the name exists.** In `capstone/platform`:

```bash
LB=$(terraform output -raw store_load_balancer)
curl -I --connect-to "::$LB:443" https://store.dev.example.com
```

You should see `HTTP/2 200`.

**Read more:** [aws_acm_certificate data source](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/acm_certificate) · [merge](https://developer.hashicorp.com/terraform/language/functions/merge)

## 12.4 Serve users faster

**New idea: edge caching.** Keeping copies close to users.

CloudFront keeps copies of your pages in many places around the world. From [edge/cdn.tf](../capstone/edge/cdn.tf), one public site for each load balancer:

```hcl
  sites = {
    store = local.platform.store_load_balancer
    web   = local.infra.web_load_balancer.dns_name
  }
```

`store` is the store that customers use. `web` is the back office for staff, on the EC2 servers from module 6.

| Requests | Rule | Why |
|---|---|---|
| Pages | Cached | They are the same for everybody |
| `/api/*` | Never cached | An order must reach the order service every time |

**Before you cache something, ask:** is it the same for everybody? If it isn't, don't cache it.

**Deploy it.** Set `domain_name` and `alert_email` in `capstone/edge/envs/dev.tfvars`, then:

```bash
cd capstone/edge        # from the top of the repository
terraform init -backend-config=envs/dev.backend.hcl
terraform apply -var-file=envs/dev.tfvars      # 14 to add
terraform output urls
```

**See the cache work.** Run this twice, and look at `x-cache`. First it says `Miss`, then `Hit`:

```bash
curl -sI https://store.dev.example.com | grep -i x-cache
curl -sI https://store.dev.example.com | grep -i x-cache
```

**Clear the cache after you change a page.** Otherwise visitors may see the old copy for up to a day:

```bash
terraform output distribution_ids
aws cloudfront create-invalidation --distribution-id DISTRIBUTION_ID --paths "/*"
```

**Read more:** [aws_cloudfront_distribution](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudfront_distribution) · [aws_route53_record alias](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record)

## 12.5 Block common attacks

**New idea: web application firewall.** Filtering harmful requests.

A security group looks at addresses and ports. AWS WAF reads the request itself. We use rule groups that AWS writes and updates. From [edge/waf.tf](../capstone/edge/waf.tf):

```hcl
  waf_rule_groups = [
    "AWSManagedRulesAmazonIpReputationList",
    "AWSManagedRulesCommonRuleSet",
    "AWSManagedRulesKnownBadInputsRuleSet",
    "AWSManagedRulesSQLiRuleSet",
  ]
```

It is already running, because you applied it with CloudFront.

**Test it on your own site only.** This sends a harmless example of a script attack:

```bash
curl -s -o /dev/null -w "%{http_code}\n" -G https://store.dev.example.com/ \
  --data-urlencode "q=<script>alert(1)</script>"
```

You should see `403`, which means forbidden.

**Close the way around it.** The load balancers still have their own public addresses. Add this line to `envs/dev.tfvars` in **both** `capstone/infra` and `capstone/platform`, then apply both, infra first:

```hcl
cloudfront_only = true
```

```bash
cd capstone/infra       # from the top of the repository
terraform apply -var-file=envs/dev.tfvars
cd ../platform
terraform apply -var-file=envs/dev.tfvars
```

Now the load balancers accept traffic only from CloudFront's addresses. All CloudFront customers share those addresses, so a secret header would be stricter still.

At work, start new rules in **count** mode, which only records what they would block.

**Read more:** [aws_wafv2_web_acl](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/wafv2_web_acl) · [AWS managed rule groups](https://docs.aws.amazon.com/waf/latest/developerguide/aws-managed-rule-groups-list.html)

## 12.6 See what is happening

**New idea: metric alarm.** A rule that fires when a number crosses a limit.

CloudWatch collects **metrics** (numbers over time) and **logs** (text that programs write). Our alarms are in one map in [edge/monitoring.tf](../capstone/edge/monitoring.tf):

| Alarm | Fires when |
|---|---|
| `tfcourse-dev-web-unhealthy-servers` | A back office server fails its health check |
| `tfcourse-dev-store-errors` | More than 5% of the store's requests fail |
| `tfcourse-dev-failed-orders` | An order failed three times and needs a person. See [lecture 11.10](11-database-secrets-images.md#1110-handle-failed-orders). |
| `tfcourse-dev-database-disk-low` | The database has less than 2 GB of free disk |

```hcl
  period              = 60
  evaluation_periods  = 3
  treat_missing_data  = "notBreaching"
```

It looks every 60 seconds, and fires only after three bad results in a row. If alarms ring for nothing, people stop listening to them.

**See the alarms and the database's log**

```bash
aws cloudwatch describe-alarms --alarm-name-prefix tfcourse-dev --region us-east-1 \
  --query "MetricAlarms[].[AlarmName,StateValue]" --output table
aws logs tail /aws/rds/instance/tfcourse-dev/postgresql --since 1h --region us-east-1
```

On Windows, Git Bash changes names that start with `/`. Put `MSYS_NO_PATHCONV=1` in front of the second command.

The dashboard is in the CloudWatch console, under **Dashboards**, and is called `tfcourse-dev`.

We create the log group ourselves, so that old logs are deleted after 14 days. If AWS creates it, it keeps them forever, and you pay for them:

```hcl
resource "aws_cloudwatch_log_group" "postgres" {
  name              = "/aws/rds/instance/${var.name}/postgresql"
  retention_in_days = 14
}
```

**Read more:** [aws_cloudwatch_metric_alarm](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_metric_alarm) · [aws_cloudwatch_dashboard](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_dashboard)

## 12.7 Get told when it breaks

**New idea: publish and subscribe.** One message, many receivers.

An alarm sends one message to a **topic**. Anybody who is interested subscribes to the topic. On AWS, this is SNS.

```hcl
resource "aws_sns_topic" "alerts" {
  name = "${local.name}-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}
```

```hcl
  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
```

**Confirm your email.** AWS sent you a message when you applied. Click the link in it, or you won't get any alerts. Look in your spam folder too.

**Set off an alarm on purpose:**

```bash
aws cloudwatch set-alarm-state \
  --alarm-name tfcourse-dev-store-errors \
  --state-value ALARM \
  --state-reason "Testing the alert" \
  --region us-east-1
```

You get one email now, and a second one that says OK after CloudWatch looks at the real numbers.

**If you are stopping here,** destroy `edge`, then `platform`, then `infra`, and keep `domain`. The commands are in [lecture 13.5](13-capstone.md#135-tear-it-all-down-and-what-comes-next).

**Read more:** [aws_sns_topic](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sns_topic) · [aws_sns_topic_subscription](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sns_topic_subscription)

---

[← Module 11](11-database-secrets-images.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 13 →](13-capstone.md)

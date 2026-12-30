[Course home](../README.md) · [Module 12](12-advanced-patterns.md)

# Optional: your own domain

With this page the store gets an address of your own, such as `store.dev.example.com`, and HTTPS on the load balancers too. **You can skip it.** Nothing in the course needs it.

**You need** a domain name that you own. The examples use `dev.example.com`. Use your own domain wherever you see it.

**Extra cost:** the domain itself, and $0.50 a month for its DNS zone while you keep it. A .com is often $10 to $15 a year.

**When:** after [lecture 12.4](12-advanced-patterns.md#124-work-in-two-regions). Lectures 12.1 to 12.4 explain every idea that you use here.

The code is in [capstone/domain](../capstone/domain). It has its own state, because you destroy the rest often and should keep the zone. A new zone gets new name servers, and you would have to enter them again.

## Step 1. Create the zone

Enter your domain in `capstone/domain/envs/dev.tfvars`:

```hcl
domain_name = "dev.example.com"
```

Create only the zone, as in [lecture 12.1](12-advanced-patterns.md#121-apply-in-two-steps):

```bash
cd capstone/domain      # from the top of the repository
terraform init -backend-config=envs/dev.backend.hcl
terraform apply -var-file=envs/dev.tfvars -target=aws_route53_zone.this      # 1 to add
terraform state show aws_route53_zone.this      # look for name_servers
```

## Step 2. Enter the name servers

Do this where you manage the domain:

- For a main domain, such as `example.com`, replace its name servers with the four from step 1.
- For a part of one, such as `dev.example.com`, add a record of type **NS** for `dev` with all four values.

Wait until this shows the four AWS servers. It can take minutes, or sometimes a day:

```bash
dig +short NS dev.example.com
```

On Windows without `dig`, use `nslookup -type=NS dev.example.com`.

## Step 3. Get the certificate

```bash
terraform apply -var-file=envs/dev.tfvars      # 3 to add
```

Terraform publishes the record, and waits until AWS has issued the certificate. That usually takes a few minutes. If it waits much longer, stop it with Ctrl+C, check step 2 again, and apply once more.

Leave the record where it is. AWS uses it to renew the certificate.

## Step 4. Turn on HTTPS

Add this line to `envs/dev.tfvars` in `capstone/infra`, `capstone/platform` **and** `capstone/edge`:

```hcl
domain_name = "dev.example.com"
```

Apply `infra` first, then `platform`:

```bash
cd capstone/infra       # from the top of the repository
terraform apply -var-file=envs/dev.tfvars
cd ../platform
terraform apply -var-file=envs/dev.tfvars
```

`infra` shows a warning from its check, because `web.dev.example.com` doesn't exist until step 5. Test the certificate already now, in `capstone/platform`:

```bash
LB=$(terraform output -raw store_load_balancer)
curl -I --connect-to "::$LB:443" https://store.dev.example.com      # HTTP/2 200
```

> The edge layer works with `infra` and `platform` in us-east-1 only.

## Step 5. Give the sites their names

```bash
cd capstone/edge        # from the top of the repository
terraform init -backend-config=envs/dev.backend.hcl
terraform apply -var-file=envs/dev.tfvars      # 16 to add, if edge was not running yet
terraform output urls
```

Open `https://store.dev.example.com`. If `edge` was already running, the plan adds 4 DNS records and changes the two distributions.

## Step 6. Close the way around the firewall

Now let the load balancers accept traffic only from CloudFront. Add this line to `envs/dev.tfvars` in **both** `capstone/infra` and `capstone/platform`, and apply both, `infra` first:

```hcl
cloudfront_only = true
```

After this, the address of the load balancer no longer answers. All CloudFront customers share the same addresses, so a secret header would be stricter still.

## Remove it

Destroy `edge`, `platform` and `infra` first, as in [lecture 14.2](14-finish.md#142-clean-up-and-next-steps). You can keep the zone for next time. To remove it:

```bash
cd capstone/domain      # from the top of the repository
terraform destroy -var-file=envs/dev.tfvars
```

Then remove the name servers where you manage the domain, and delete the `domain_name` and `cloudfront_only` lines from the `dev.tfvars` files.

**Read more:** [aws_route53_zone](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_zone) · [aws_acm_certificate](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate) · [DNS validation](https://docs.aws.amazon.com/acm/latest/userguide/dns-validation.html)

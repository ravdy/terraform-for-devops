[← Module 5](05-dynamic-code.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 7 →](07-modules.md)

# Module 6: Control how resources change, with a web tier

You put a group of web servers into your network, and learn to change them without downtime.

**Finished code:** [labs/06-web-tier](../labs/06-web-tier) · **Cost:** about $0.10 an hour

```mermaid
flowchart LR
  user([Visitor]) --> alb["Load balancer<br/>public subnets"]
  alb --> tg[Target group<br/>health checks]
  tg --> s1["Server, zone a<br/>private subnet"]
  tg --> s2["Server, zone b<br/>private subnet"]
  asg[Auto Scaling group] -. keeps 2 to 4 running .-> s1
  asg -.-> s2
```

The load balancer is the front door. The Auto Scaling group keeps the right number of servers running, and builds each one from a recipe called a launch template.

**Start with the network from module 5,** and type only the new parts yourself:

```bash
mkdir -p practice/06-web-tier                 # from the top of the repository
cp labs/06-web-tier/{providers,variables,network}.tf practice/06-web-tier/
cd practice/06-web-tier
terraform init
```

In each lecture you add blocks to a new file, `web.tf`. Run `terraform validate` as you go. You build everything at the end, in lecture 6.6.

**Lectures**

- [6.1 Break a dependency cycle](#61-break-a-dependency-cycle)
- [6.2 Generate files from templates](#62-generate-files-from-templates)
- [6.3 Write IAM policies in HCL](#63-write-iam-policies-in-hcl)
- [6.4 Optional nested blocks](#64-optional-nested-blocks)
- [6.5 Replace without downtime](#65-replace-without-downtime)
- [6.6 Share control with AWS](#66-share-control-with-aws)
- [6.7 Recap and practice](#67-recap-and-practice)

## 6.1 Break a dependency cycle

**New term: cycle.** Two resources that each need the other one first.

The load balancer may talk only to the servers, and the servers accept traffic only from the load balancer. That is good security. Let's write it the obvious way, with the rules inside each group.

**Step 1. See the problem.** This is for reading only:

```hcl
resource "aws_security_group" "alb" {
  egress {
    security_groups = [aws_security_group.web.id]     # needs web first
  }
}

resource "aws_security_group" "web" {
  ingress {
    security_groups = [aws_security_group.alb.id]     # needs alb first
  }
}
```

```text
Error: Cycle:
  aws_security_group.alb
  aws_security_group.web
```

It is like two people at a door, and each says: after you. Terraform can't start with either of them.

**Step 2. Split them.** First create two empty groups. Then add the rules as resources of their own. Put this in `web.tf`:

```hcl
resource "aws_security_group" "alb" {
  name_prefix = "${var.name}-alb-"
  description = "Load balancer"
  vpc_id      = aws_vpc.this.id
}

resource "aws_security_group" "web" {
  name_prefix = "${var.name}-web-"
  description = "Web servers"
  vpc_id      = aws_vpc.this.id
}

resource "aws_vpc_security_group_egress_rule" "alb_to_web" {
  security_group_id            = aws_security_group.alb.id
  description                  = "HTTP to the web servers"
  referenced_security_group_id = aws_security_group.web.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
}

resource "aws_vpc_security_group_ingress_rule" "web_from_alb" {
  security_group_id            = aws_security_group.web.id
  description                  = "HTTP from the load balancer only"
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
}
```

Now the groups need nothing from each other, and the rules come last. **This is the general answer to a cycle: take the part that connects them, and make it a separate resource.**

Two more rules complete the picture. Copy `alb_from_internet` and `web_out`, and the `locals` block they use, from the [finished web.tf](../labs/06-web-tier/web.tf).

```bash
terraform validate
```

**Good to know:** don't mix rules inside a group with separate rules for the same group. They overwrite each other.

**Read more:** [Ingress rule](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) · [Egress rule](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule)

## 6.2 Generate files from templates

**New term: templatefile.** A function that fills the gaps in a file with your values.

In module 3 the startup script was inside the Terraform code. With twenty lines, nobody can read either of them any more. So the script gets a file of its own. But it still needs values from Terraform.

Think of a letter that says "Dear ____". The letter stays the same, and the name is filled in each time.

**Step 1. The template.** Create `templates/user_data.sh.tftpl`:

```bash
#!/bin/bash
dnf install -y nginx
echo "<h1>${title}</h1><p>Served by $(hostname -f)</p>" > /usr/share/nginx/html/index.html
systemctl enable --now nginx
```

Terraform fills in `${title}`. The server itself fills in `$(hostname -f)` when it starts. Don't run this file yourself.

**Step 2. Try it first**

```bash
terraform console
```

```text
> templatefile("templates/user_data.sh.tftpl", { title = "Hello" })
```

You should see the script with `Hello` in it.

**Step 3. How the launch template uses it.** You add this line in lecture 6.5:

```hcl
  user_data = base64encode(templatefile("${path.module}/templates/user_data.sh.tftpl", {
    title = "Hello from ${var.name}"
  }))
```

- `path.module` is the folder that this code is in. Always use it for file paths, so that the code works from anywhere.
- `base64encode` turns the text into the form that a launch template asks for.

**If you see** `vars map does not contain key`, the template uses a name that you didn't pass in. A misspelled name is a mistake that Terraform finds before AWS does.

**Read more:** [templatefile](https://developer.hashicorp.com/terraform/language/functions/templatefile) · [path.module](https://developer.hashicorp.com/terraform/language/expressions/references#filesystem-and-workspace-info)

## 6.3 Write IAM policies in HCL

**New term: policy document.** A data source that turns HCL into the JSON of an IAM policy.

AWS permissions are written in JSON. One missing comma, and nothing works. If you write them in HCL, Terraform checks them, and you can use references as everywhere else.

We want to open a shell on a server without SSH keys. AWS can do that with Session Manager, if the server has the right role.

**Step 1. Who may use the role?** Add to `web.tf`:

```hcl
data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}
```

In plain words: the EC2 service may put on this role. It is a data source, but it asks AWS nothing. It only builds text.

**Step 2. The role, its permissions, and the wrapper that lets a server carry it**

```hcl
resource "aws_iam_role" "web" {
  name_prefix        = "${var.name}-web-"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.web.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "web" {
  name_prefix = "${var.name}-web-"
  role        = aws_iam_role.web.name
}
```

**Step 3. Look at the JSON**

```bash
terraform console -plan
```

```text
> data.aws_iam_policy_document.ec2_assume.json
```

You see the JSON that AWS gets. `-plan` is needed because the policy document is a data source.

**Read more:** [Policy document](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) · [aws_iam_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role)

## 6.4 Optional nested blocks

**New term: dynamic block.** A nested block that Terraform writes for you, as often as you ask.

With a certificate, our load balancer should send visitors to HTTPS. Without one, it should pass them straight to the servers. An argument can be switched with a condition. But the redirect is a whole block, and you can't put a block behind a question mark.

**Step 1. The load balancer and its target group**

```hcl
resource "aws_lb" "web" {
  name               = "${var.name}-web"
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = [for s in aws_subnet.public : s.id]

  # Without the internet route, an internet-facing load balancer cannot be created.
  depends_on = [aws_route.public_internet]
}

resource "aws_lb_target_group" "web" {
  name     = "${var.name}-web"
  port     = 80
  protocol = "HTTP"
  vpc_id   = aws_vpc.this.id

  health_check {
    path    = "/"
    matcher = "200"
  }
}
```

**Step 2. The listener.** It waits on a port and decides what to do with each request:

```hcl
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.web.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = local.https_enabled ? "redirect" : "forward"
    target_group_arn = local.https_enabled ? null : aws_lb_target_group.web.arn

    dynamic "redirect" {
      for_each = local.https_enabled ? [1] : []

      content {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }
  }
}
```

- `for_each` with one item writes the `redirect` block once. With an empty list, there is no block.
- `content` holds what goes inside the block.
- `null` means: act as if I never wrote this argument.

**Step 3. See both versions.** The HTTPS listener in the [finished web.tf](../labs/06-web-tier/web.tf) works in a similar way, with `count`. Copy it too, and compare:

```bash
terraform plan
terraform plan -var="certificate_arn=arn:aws:acm:us-east-1:111122223333:certificate/example"
```

Only the second plan has a `redirect` block. The certificate is made up, so don't apply it. A real one needs a domain, which is [optional](optional-domain.md) in this course.

**A rule of thumb:** if you can write a block by hand, do that. Dynamic blocks are harder to read.

**Read more:** [Dynamic blocks](https://developer.hashicorp.com/terraform/language/expressions/dynamic-blocks) · [aws_lb_listener](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener)

## 6.5 Replace without downtime

**New terms**

- **lifecycle block:** settings that change how Terraform treats a resource.
- **create_before_destroy:** build the new one first, and only then remove the old one.

Do you remember the security group in lecture 3.5? Terraform wanted to delete the old one first, while the server still used it. When you move house, you don't sell the old one before the new one is ready.

**Step 1. Add this to both security groups:**

```hcl
  lifecycle {
    create_before_destroy = true
  }
```

For a moment both groups exist, so they can't have the same name. That is why we use `name_prefix` and not `name`.

**Step 2. The launch template,** with the same setting. It joins the script, the role and the firewall from the earlier lectures:

```hcl
resource "aws_launch_template" "web" {
  name_prefix            = "${var.name}-web-"
  image_id               = data.aws_ami.al2023.id
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.web.id]

  user_data = base64encode(templatefile("${path.module}/templates/user_data.sh.tftpl", {
    title = "Hello from ${var.name}"
  }))

  iam_instance_profile {
    arn = aws_iam_instance_profile.web.arn
  }

  metadata_options {
    http_tokens = "required"
  }

  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "${var.name}-web" }
  }

  lifecycle {
    create_before_destroy = true
  }
}
```

It also needs the `aws_ami` data source from module 3. Copy it into `web.tf`.

**Step 3. See the difference in a plan.** You can do this once everything runs, after lecture 6.6. Change the `description` of the `alb` security group, and plan:

```text
+/- resource "aws_security_group" "alb" {
      ~ description = "Load balancer" -> "Public load balancer" # forces replacement
```

The sign is now `+/-` instead of `-/+`. **Create first, then destroy.**

| Setting | What it does |
|---|---|
| `create_before_destroy` | Builds the replacement before it removes the old one |
| `ignore_changes` | Leaves chosen settings alone. That is the next lecture. |
| `prevent_destroy` | Refuses any plan that would delete the resource. You use it in lecture 11.2. |

**Read more:** [lifecycle](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle) · [aws_launch_template](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/launch_template)

## 6.6 Share control with AWS

**New term: ignore_changes.** Terraform leaves these settings alone, even when they differ from the code.

At noon your shop gets busy, and Auto Scaling goes from two servers to four. At one o'clock a colleague runs `terraform apply` for something else. The code says two. What happens? Terraform removes two servers in the middle of the rush.

So you tell Terraform: this number isn't yours.

**Step 1. Add the group:**

```hcl
resource "aws_autoscaling_group" "web" {
  name_prefix         = "${var.name}-web-"
  min_size            = var.capacity.min
  desired_capacity    = var.capacity.desired
  max_size            = var.capacity.max
  vpc_zone_identifier = [for s in aws_subnet.private : s.id]
  target_group_arns   = [aws_lb_target_group.web.arn]
  health_check_type   = "ELB"

  launch_template {
    id      = aws_launch_template.web.id
    version = aws_launch_template.web.latest_version
  }

  instance_refresh {
    strategy = "Rolling"

    preferences {
      min_healthy_percentage = 50
    }
  }

  lifecycle {
    # The scaling policy changes this number, so Terraform must leave it alone.
    ignore_changes = [desired_capacity]
  }

  # New servers download nginx as they boot, so outbound routing must be ready.
  depends_on = [aws_route.private_nat, aws_route_table_association.private]
}
```

Terraform still sets the first value and owns the limits, `min_size` and `max_size`. Between them, AWS decides.

`instance_refresh` replaces the servers in turn when the launch template changes, and keeps at least half of them healthy.

**Step 2. The scaling rule and the output.** Copy `aws_autoscaling_policy.cpu` from the [finished web.tf](../labs/06-web-tier/web.tf), and the file `outputs.tf`.

**Step 3. Build it**

```bash
terraform apply         # 34 to add
```

The servers need a few minutes to start. Then ask for the page several times, and watch the server name change:

```bash
URL=$(terraform output -raw web_url)
for i in 1 2 3 4 5 6; do curl -s "$URL"; done
```

A `502` or `503` error means that the servers aren't healthy yet. Wait a few minutes and try again.

**Step 4. Prove it.** Play the part of Auto Scaling, and ask for three servers:

```bash
ASG=$(aws autoscaling describe-auto-scaling-groups --region us-east-1 \
  --query "AutoScalingGroups[?starts_with(AutoScalingGroupName, 'tfcourse-dev-web')].AutoScalingGroupName" --output text)
aws autoscaling set-desired-capacity --region us-east-1 --auto-scaling-group-name "$ASG" --desired-capacity 3
terraform plan          # No changes
```

Without `ignore_changes`, the plan would want to go back to two.

**Use it with care.** Every setting that you ignore is one that your code no longer controls.

**Read more:** [ignore_changes](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle) · [aws_autoscaling_group](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/autoscaling_group)

## 6.7 Recap and practice

**What you learned**

| Problem | Answer |
|---|---|
| Two resources need each other | Move the connection into a resource of its own |
| A script needs values from Terraform | `templatefile` |
| A long JSON policy | `aws_iam_policy_document` |
| A block that is needed only sometimes | A `dynamic` block |
| A replacement must not cause downtime | `create_before_destroy` |
| AWS changes a setting by itself | `ignore_changes` |

**Your turn.** Release a new version of the web page with no downtime. Your web tier from lecture 6.6 is running:

1. In a second terminal, keep asking for the page:

   ```bash
   URL=$(terraform output -raw web_url)
   while true; do curl -s -m 2 -w " %{http_code}\n" "$URL"; sleep 1; done
   ```

2. Change the `title` text in `web.tf`.
3. Predict what the plan says about the launch template and the group. Then run it.
4. Apply, and watch the second terminal. For a while you see both versions, and never an error page.
5. Stop the loop with Ctrl+C, and run `terraform destroy`.

<details>
<summary>What the plan says</summary>

Both are updated in place: `0 to add, 2 to change, 0 to destroy`. The launch template gets a new version, and the group starts an instance refresh. The servers are replaced by AWS, not by Terraform, so they don't appear in the plan.

</details>

**Bonus:** terminate one server in the EC2 console. The site stays up, and a new server appears after a few minutes.

**Finished code:** [labs/06-web-tier](../labs/06-web-tier)

**Next:** in module 7 you turn this code into modules, so that you can use it again.

---

[← Module 5](05-dynamic-code.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 7 →](07-modules.md)

[← Module 5](05-vpc.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 7 →](07-modules.md)

# Module 6: Load-balanced EC2

You build a group of web servers that shares visitors between zones and replaces failed servers by itself.

**Finished code:** [labs/06-web-tier](../labs/06-web-tier) · **Cost:** about $0.10 an hour

**Lectures**

- [6.1 Design the web tier](#61-design-the-web-tier)
- [6.2 Security groups that trust each other](#62-security-groups-that-trust-each-other)
- [6.3 Launch template and IAM role](#63-launch-template-and-iam-role)
- [6.4 The load balancer](#64-the-load-balancer)
- [6.5 Auto Scaling and safe changes](#65-auto-scaling-and-safe-changes)

## 6.1 Design the web tier

**New idea: load balancing.** Sharing requests between healthy servers.

```mermaid
flowchart LR
  user([Visitor]) --> alb["Application Load Balancer<br/>public subnets"]
  alb --> tg[Target group<br/>health checks]
  tg --> s1["Server, zone a<br/>private subnet"]
  tg --> s2["Server, zone b<br/>private subnet"]
  asg[Auto Scaling group] -. keeps 2 to 4 running .-> s1
  asg -.-> s2
```

| Part | Job |
|---|---|
| **Application Load Balancer (ALB)** | The front door. It passes each request to a server. |
| **Target group** | The list of servers, and the health check for each one |
| **Auto Scaling group** | Keeps the right number of servers running |
| **Launch template** | The recipe for a new server: image, size, firewall and startup script |

This lab is the network from module 5 plus one new file, [web.tf](../labs/06-web-tier/web.tf). If you type your own version, add `web.tf` to your module 5 folder, and add the new variables and output.

**Read more:** [What is an Application Load Balancer?](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/introduction.html)

## 6.2 Security groups that trust each other

**New idea: security group reference.** Allowing a group, not an address.

The load balancer accepts traffic from anywhere:

```hcl
resource "aws_vpc_security_group_ingress_rule" "alb_from_internet" {
  for_each = toset(local.listener_ports)

  security_group_id = aws_security_group.alb.id
  description       = "Port ${each.value} from the internet"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = tonumber(each.value)
  to_port           = tonumber(each.value)
}
```

`for_each` needs a set, so `toset` converts the list. Its values are text, so `tonumber` turns them back into numbers.

The servers accept traffic only from the load balancer's security group:

```hcl
resource "aws_vpc_security_group_ingress_rule" "web_from_alb" {
  security_group_id            = aws_security_group.web.id
  description                  = "HTTP from the load balancer only"
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
}
```

The load balancer's addresses can change as often as they like, and the rule still works.

Each rule is its own resource. Older code writes rules inside `aws_security_group`. Don't mix the two styles on one group.

**Read more:** [Ingress rule](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) · [toset](https://developer.hashicorp.com/terraform/language/functions/toset)

## 6.3 Launch template and IAM role

**New idea: IAM role.** Permissions that a server can carry.

**The startup script has its own file,** [user_data.sh.tftpl](../labs/06-web-tier/templates/user_data.sh.tftpl):

```bash
#!/bin/bash
dnf install -y nginx
echo "<h1>${title}</h1><p>Served by $(hostname -f)</p>" > /usr/share/nginx/html/index.html
systemctl enable --now nginx
```

Terraform fills in `${title}`. The server itself fills in `$(hostname -f)` when it starts. This is a template, so don't run it yourself.

```hcl
  user_data = base64encode(templatefile("${path.module}/templates/user_data.sh.tftpl", {
    title = "Hello from ${var.name}"
  }))
```

`path.module` is the folder that this code is in. Always use it for file paths.

**The role has two parts.** First, who may use it:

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

Then the role itself, what it allows, and the wrapper that lets a server carry it:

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

This policy allows Session Manager, which opens a shell on a server with no SSH key and no open port. In the EC2 console, choose a server, then **Connect**, then **Session Manager**.

**Read more:** [templatefile](https://developer.hashicorp.com/terraform/language/functions/templatefile) · [aws_launch_template](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/launch_template) · [aws_iam_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) · [Policy document](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document)

## 6.4 The load balancer

**New idea: dynamic block.** A nested block that appears only when needed.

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

A **listener** waits on a port and decides what to do with each request. Without a certificate, ours forwards to the servers. With one, it sends visitors to HTTPS:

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

- A list with one item makes the `redirect` block appear once. An empty list leaves it out.
- `null` means: act as if I never wrote this argument.
- The HTTPS listener uses `count = local.https_enabled ? 1 : 0`, so it exists only when there is a certificate. You create one in module 12.

If you can write a block by hand, do that. Dynamic blocks are harder to read.

**Read more:** [Dynamic blocks](https://developer.hashicorp.com/terraform/language/expressions/dynamic-blocks) · [aws_lb](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb) · [aws_lb_listener](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener) · [aws_lb_target_group](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_target_group)

## 6.5 Auto Scaling and safe changes

**New idea: lifecycle rule.** Changing how Terraform treats a resource.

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

| Lifecycle setting | What it does |
|---|---|
| `ignore_changes` | Leaves these settings alone when something else changes them |
| `create_before_destroy` | Builds the replacement before it removes the old one |
| `prevent_destroy` | Refuses any plan that would delete the resource |

**Build it**

```bash
cd labs/06-web-tier     # from the top of the repository
terraform init
terraform apply         # 34 to add
```

The servers need a few minutes to start. Then ask for the page several times, and watch the server name change:

```bash
URL=$(terraform output -raw web_url)
for i in 1 2 3 4 5 6; do curl -s "$URL"; done
```

A `502` or `503` error means that the servers aren't healthy yet. Wait a few minutes and try again.

**Break it.** List the servers, then terminate one of them:

```bash
aws ec2 describe-instances --region us-east-1 \
  --filters "Name=tag:Name,Values=tfcourse-dev-web" "Name=instance-state-name,Values=running" \
  --query "Reservations[].Instances[].InstanceId" --output text
aws ec2 terminate-instances --region us-east-1 --instance-ids INSTANCE_ID
```

Keep asking for the page. The site stays up, and a new server appears after a few minutes.

**Release a change.** Edit the `title` text in `web.tf` and apply again. The group replaces the servers in turn, and keeps at least half of them healthy.

**Clean up**

```bash
terraform destroy
```

**Read more:** [lifecycle](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle) · [aws_autoscaling_group](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/autoscaling_group) · [aws_autoscaling_policy](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/autoscaling_policy)

---

[← Module 5](05-vpc.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 7 →](07-modules.md)

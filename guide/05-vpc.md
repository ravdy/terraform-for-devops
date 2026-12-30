[← Module 4](04-state.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 6 →](06-web-tier.md)

# Module 5: Build a VPC

You build your own network across two Availability Zones, and learn to create many resources from one block.

**Finished code:** [labs/05-network](../labs/05-network) · **Cost:** about $0.05 an hour, mostly the NAT gateway

**Lectures**

- [5.1 Design the network](#51-design-the-network)
- [5.2 VPC, internet gateway and dependencies](#52-vpc-internet-gateway-and-dependencies)
- [5.3 Many subnets from one block](#53-many-subnets-from-one-block)
- [5.4 Functions and expressions](#54-functions-and-expressions)
- [5.5 Routing and NAT](#55-routing-and-nat)

## 5.1 Design the network

**New idea: subnet.** A slice of a network in one Availability Zone.

```mermaid
flowchart TB
  net([Internet]) <--> igw[Internet gateway]
  subgraph vpc["VPC 10.0.0.0/16"]
    subgraph a["Zone us-east-1a"]
      puba["Public subnet<br/>10.0.0.0/20"]
      nat[NAT gateway]
      pria["Private subnet<br/>10.0.128.0/20"]
    end
    subgraph b["Zone us-east-1b"]
      pubb["Public subnet<br/>10.0.16.0/20"]
      prib["Private subnet<br/>10.0.144.0/20"]
    end
  end
  igw <--> puba
  igw <--> pubb
  pria --> nat
  prib --> nat
  nat --> igw
```

| Part | What it is for |
|---|---|
| **VPC** | Your own private piece of the AWS network. `10.0.0.0/16` gives about 65,000 addresses. |
| **Availability Zone** | One or more separate data centers. Two zones keep you online if one has a problem. |
| **Public subnet** | Has a route to the internet. Load balancers live here. |
| **Private subnet** | Nobody can reach it from the internet. Servers live here. |
| **Internet gateway** | Connects the VPC to the internet |
| **NAT gateway** | Lets private servers go out for updates, but lets nobody start a connection in |

> The NAT gateway costs money for every hour it exists, even when nothing uses it. We use one for development. For production you would use one in each zone.

**Read more:** [What is Amazon VPC?](https://docs.aws.amazon.com/vpc/latest/userguide/what-is-amazon-vpc.html)

## 5.2 VPC, internet gateway and dependencies

**New idea: dependency graph.** How Terraform works out the order.

```hcl
resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = var.name }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = { Name = var.name }
}
```

The gateway refers to `aws_vpc.this.id`, so Terraform creates the VPC first. This is an **implicit dependency**. Things that don't depend on each other are created at the same time, up to ten at once.

Sometimes Terraform can't see a dependency. Then you write it yourself, and leave a comment that says why. This is an **explicit dependency**:

```hcl
resource "aws_nat_gateway" "this" {
  for_each = toset(local.nat_azs)

  allocation_id = aws_eip.nat[each.key].id
  subnet_id     = aws_subnet.public[each.key].id

  tags = { Name = "${var.name}-${each.key}" }

  # Terraform cannot see this dependency from the arguments above.
  depends_on = [aws_internet_gateway.this]
}
```

**See the graph**

```bash
cd labs/05-network             # from the top of the repository
terraform init
terraform graph -format=mermaid
```

Paste the result into [mermaid.live](https://mermaid.live) to see it as a picture.

**Read more:** [depends_on](https://developer.hashicorp.com/terraform/language/meta-arguments/depends_on) · [graph](https://developer.hashicorp.com/terraform/cli/commands/graph) · [aws_vpc](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc) · [aws_nat_gateway](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/nat_gateway)

## 5.3 Many subnets from one block

**New idea: `for_each`.** One block that makes many named copies.

| | `count` | `for_each` |
|---|---|---|
| Copies are | Numbered: `[0]`, `[1]` | Named: `["us-east-1a"]` |
| If you remove one from the middle | The later ones get new numbers, and may be rebuilt | Only that one goes |
| Use it for | Yes or no: one copy or none | Several different things |

`count`, as an example only:

```hcl
resource "aws_subnet" "example" {
  count = 2

  vpc_id     = aws_vpc.this.id
  cidr_block = "10.0.${count.index}.0/24"
}
```

`for_each`, as we use it in the lab:

```hcl
resource "aws_subnet" "public" {
  for_each = local.public_subnets

  vpc_id                  = aws_vpc.this.id
  availability_zone       = each.key
  cidr_block              = each.value
  map_public_ip_on_launch = true

  tags = {
    Name                     = "${var.name}-public-${each.key}"
    "kubernetes.io/role/elb" = "1"
  }
}
```

The map has the zone as its key and the address range as its value. In the state, the subnets are called `aws_subnet.public["us-east-1a"]` and so on. The Kubernetes tag marks the subnets for public load balancers, and module 10 needs it.

An address with quotes in it needs single quotes around it in the terminal:

```bash
terraform state show 'aws_subnet.public["us-east-1a"]'
```

**Read more:** [for_each](https://developer.hashicorp.com/terraform/language/meta-arguments/for_each) · [count](https://developer.hashicorp.com/terraform/language/meta-arguments/count) · [aws_subnet](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/subnet)

## 5.4 Functions and expressions

**New idea: `for` expression.** Building a list or map from another one.

These are in the `locals` block of [network.tf](../labs/05-network/network.tf):

```hcl
locals {
  azs = slice(data.aws_availability_zones.available.names, 0, var.az_count)

  # { "us-east-1a" = "10.0.0.0/20", "us-east-1b" = "10.0.16.0/20" }
  public_subnets = {
    for i, az in local.azs : az => cidrsubnet(var.vpc_cidr, 4, i)
  }

  # Private ranges start at block 8, so the two groups never overlap.
  private_subnets = {
    for i, az in local.azs : az => cidrsubnet(var.vpc_cidr, 4, i + 8)
  }

  nat_azs = var.single_nat_gateway ? [local.azs[0]] : local.azs
}
```

| Expression | Meaning |
|---|---|
| `slice(list, 0, 2)` | The first two items of the list |
| `for i, az in local.azs : az => ...` | For each zone and its number, make an entry with the zone as the key |
| `cidrsubnet("10.0.0.0/16", 4, 8)` | Cut the network into 16 equal pieces (4 more bits) and take piece 8 |
| `condition ? a : b` | If the condition is true use `a`, otherwise use `b` |

**Try them**

```bash
terraform console
```

```text
> cidrsubnet("10.0.0.0/16", 4, 0)
"10.0.0.0/20"
> cidrsubnet("10.0.0.0/16", 4, 8)
"10.0.128.0/20"
> exit
```

You don't need to learn all the functions. Look them up when you need one.

**Read more:** [for expressions](https://developer.hashicorp.com/terraform/language/expressions/for) · [Conditionals](https://developer.hashicorp.com/terraform/language/expressions/conditionals) · [All functions](https://developer.hashicorp.com/terraform/language/functions) · [cidrsubnet](https://developer.hashicorp.com/terraform/language/functions/cidrsubnet)

## 5.5 Routing and NAT

**New idea: route table.** Directions for network traffic.

A subnet is public because of its route table, not because of its name.

**Public: straight to the internet gateway**

```hcl
resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}
```

**Private: out through a NAT gateway**

```hcl
resource "aws_route" "private_nat" {
  for_each = aws_route_table.private

  route_table_id         = each.value.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[var.single_nat_gateway ? local.azs[0] : each.key].id
}
```

The lab also has an S3 endpoint. It is free, and it gives private subnets a direct path to S3 that skips the NAT gateway.

**Build it**

```bash
cd labs/05-network      # from the top of the repository
terraform init
terraform apply         # 19 to add
terraform output
```

The NAT gateway takes a minute or two. Then open the VPC in the console and look at its **Resource map**.

**Experiment, plan only**

```bash
terraform plan -var="az_count=3"
terraform plan -var="single_nat_gateway=false"
```

**Clean up**

```bash
terraform destroy
```

The finished lab for module 6 has its own copy of this network, so destroy this one before you start that lab. If you are typing the code in your own folder, you can keep it running and add to it.

**Read more:** [aws_route_table](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table) · [aws_route](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route) · [aws_vpc_endpoint](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_endpoint)

---

[← Module 4](04-state.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 6 →](06-web-tier.md)

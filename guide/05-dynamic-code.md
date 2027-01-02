[← Module 4](04-state.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 6 →](06-control-changes.md)

# Module 5: Dynamic code, with a VPC

You write one block that creates many resources, and let Terraform calculate the rest. By the end you have a network across two Availability Zones.

**Finished code:** [labs/05-network](../labs/05-network) · **Cost:** about $0.05 an hour, mostly the NAT gateway

**The network in one minute.** You know these parts from AWS:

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

A public subnet has a route to the internet. A private subnet can go out through the NAT gateway, for updates, but nobody can come in.

Work in your own folder. Copy the settings from the finished lab, so that you can concentrate on the new parts:

```bash
mkdir -p practice/05-network                                   # from the top of the repository
cp labs/05-network/providers.tf labs/05-network/variables.tf practice/05-network/
cd practice/05-network
terraform init
```

**Lectures**

- [5.1 How Terraform finds the order](#51-how-terraform-finds-the-order)
- [5.2 Copies with count](#52-copies-with-count)
- [5.3 Copies with for_each](#53-copies-with-for_each)
- [5.4 Calculate, don't type](#54-calculate-dont-type)
- [5.5 Shape your data](#55-shape-your-data)
- [5.6 One switch, two designs](#56-one-switch-two-designs)
- [5.7 Chain your resources](#57-chain-your-resources)
- [5.8 Recap and practice](#58-recap-and-practice)

## 5.1 How Terraform finds the order

**New term: dependency graph.** Terraform's map of what must be built before what.

You never told Terraform to create the firewall before the server, and it still did. How did it know?

Create `network.tf`:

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

The gateway refers to `aws_vpc.this.id`. It can't have that ID before the VPC exists, so Terraform builds the VPC first. **Every reference is also an order.** The order of the blocks in the file doesn't matter.

Things that don't depend on each other are built at the same time, up to ten at once. When you destroy, the order is reversed.

**See the graph**

```bash
terraform graph
```

```text
  "aws_internet_gateway.this" -> "aws_vpc.this";
```

The arrow means: needs. For a picture, paste the whole output into an online Graphviz viewer.

**Try it.** Move the gateway block above the VPC, and run `terraform plan`. Nothing changes.

**Read more:** [Dependency graph](https://developer.hashicorp.com/terraform/internals/graph) · [graph command](https://developer.hashicorp.com/terraform/cli/commands/graph) · [aws_vpc](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc)

## 5.2 Copies with count

**New terms**

- **count:** how many copies of a block you want.
- **Index:** the number of each copy. It starts at 0.

You need a subnet in each zone. You could write the block twice, or let Terraform copy it. Add this to `network.tf`:

```hcl
resource "aws_subnet" "example" {
  count = 2

  vpc_id     = aws_vpc.this.id
  cidr_block = "10.0.${count.index}.0/24"
}
```

```bash
terraform plan
```

The plan shows two subnets, `aws_subnet.example[0]` and `aws_subnet.example[1]`, with the ranges `10.0.0.0/24` and `10.0.1.0/24`.

**The problem.** Copies made from a list are known only by their number. Say the list is `a, b, c`, and you delete `b`:

| Number | Before | After | What Terraform does |
|---|---|---|---|
| `[0]` | a | a | Nothing |
| `[1]` | b | c | Changes b into c, often by replacing it |
| `[2]` | c | | Destroys c |

You wanted to remove one, and Terraform touched two. It is like a queue: when somebody in the middle leaves, everybody behind them gets a new number.

**When to use `count`:** when the copies are all the same, or for one copy or none. For anything with a name of its own, use the next lecture.

Delete the `example` block before you go on.

**Read more:** [count](https://developer.hashicorp.com/terraform/language/meta-arguments/count)

## 5.3 Copies with for_each

**New terms**

- **for_each:** makes one copy for each item, and gives it the item's name.
- **each:** the item that belongs to this copy.
- **Set:** a list in which every value appears once and the order doesn't matter.

Now the copies have names instead of numbers. If one leaves, the others don't notice.

Add this to `network.tf`:

```hcl
resource "aws_subnet" "public" {
  for_each = {
    "us-east-1a" = "10.0.0.0/20"
    "us-east-1b" = "10.0.16.0/20"
  }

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

A map has a key and a value for each item. Here `each.key` is the zone, and `each.value` is the address range. The Kubernetes tag marks the subnets for public load balancers, and module 10 needs it.

```bash
terraform plan
```

The addresses are now `aws_subnet.public["us-east-1a"]` and `aws_subnet.public["us-east-1b"]`.

**Only names, no values?** Then use a set. `for_each` doesn't accept a list, so turn it into a set first:

```hcl
  for_each = toset(["us-east-1a", "us-east-1b"])
```

In a set, `each.key` and `each.value` are the same.

| | `count` | `for_each` |
|---|---|---|
| Copies are | Numbered | Named |
| Remove one from the middle | The later ones move up | Only that one goes |
| Use it for | Identical copies, or one or none | Different things with names |

**If you see** `Invalid for_each argument`, the names depend on something that AWS hasn't created yet. Use names that you know before the apply.

**Read more:** [for_each](https://developer.hashicorp.com/terraform/language/meta-arguments/for_each) · [aws_subnet](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/subnet)

## 5.4 Calculate, don't type

**New terms**

- **Function:** takes values in and gives a result back.
- **terraform console:** a place to try expressions, without changing anything.

`10.0.0.0/20`, `10.0.16.0/20`. Did you work those out in your head? One wrong digit, and two subnets overlap. Let Terraform do the calculation.

```bash
terraform console
```

```text
> cidrsubnet("10.0.0.0/16", 4, 0)
"10.0.0.0/20"
> cidrsubnet("10.0.0.0/16", 4, 1)
"10.0.16.0/20"
> cidrsubnet("10.0.0.0/16", 4, 8)
"10.0.128.0/20"
> exit
```

Imagine that the network is a cake. The `4` cuts it into 16 equal pieces, because four more bits make 2 x 2 x 2 x 2. The last number says which piece you want, counted from 0.

**Look up the zones too,** instead of typing them. Add this at the top of `network.tf`:

```hcl
data "aws_availability_zones" "available" {
  state = "available"

  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, var.az_count)
}
```

`slice` takes the first `az_count` zones from the list. The filter leaves out special zones that you first have to switch on.

```bash
terraform console -plan
```

```text
> local.azs
> upper(var.name)
"TFCOURSE-DEV"
> exit
```

`-plan` lets the console read data sources, such as the list of zones. Without it you only see `(known after apply)`.

You don't need to learn all the functions. Look them up when you need one.

**Read more:** [All functions](https://developer.hashicorp.com/terraform/language/functions) · [cidrsubnet](https://developer.hashicorp.com/terraform/language/functions/cidrsubnet) · [console](https://developer.hashicorp.com/terraform/cli/commands/console)

## 5.5 Shape your data

**New term: `for` expression.** Builds a new list or map from another one.

You have a list of zones. `for_each` needs a map, with a zone and its address range. A `for` expression turns one into the other.

Extend the `locals` block:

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
}
```

Read it like a sentence: **for** each number `i` and zone `az` **in** the list, make an entry with the zone as the key and the range as the value.

| You write | You get |
|---|---|
| `[for x in list : ...]` | A list |
| `{ for x in list : key => value }` | A map |
| `[for x in list : x if x != "b"]` | Only the items that pass the test |

**Use them.** In the public subnets, replace the map that you typed:

```hcl
  for_each = local.public_subnets
```

Then add the private subnets:

```hcl
resource "aws_subnet" "private" {
  for_each = local.private_subnets

  vpc_id            = aws_vpc.this.id
  availability_zone = each.key
  cidr_block        = each.value

  tags = {
    Name                              = "${var.name}-private-${each.key}"
    "kubernetes.io/role/internal-elb" = "1"
  }
}
```

**Try it.** A database needs a third group, with no way to the internet at all: isolated subnets. Work out their ranges in the console, starting at block 12:

```text
> { for i, az in local.azs : az => cidrsubnet(var.vpc_cidr, 4, i + 12) }
{
  "us-east-1a" = "10.0.192.0/20"
  "us-east-1b" = "10.0.208.0/20"
}
```

You add these subnets for real in lecture 11.1.

**Read more:** [for expressions](https://developer.hashicorp.com/terraform/language/expressions/for)

## 5.6 One switch, two designs

**New term: conditional expression.** Chooses between two values.

A NAT gateway costs money every hour. For development, one is enough. In production you want one in each zone, so that a broken zone doesn't cut off the others. Two designs, one code base.

```text
condition ? value if true : value if false
```

Add this line to `locals`:

```hcl
  nat_azs = var.single_nat_gateway ? [local.azs[0]] : local.azs
```

In plain words: one shared gateway? Then a list with only the first zone. Otherwise, all the zones.

Now the gateways. Each one needs a fixed public address, called an Elastic IP:

```hcl
resource "aws_eip" "nat" {
  for_each = toset(local.nat_azs)

  domain = "vpc"

  tags = { Name = "${var.name}-nat-${each.key}" }
}

resource "aws_nat_gateway" "this" {
  for_each = toset(local.nat_azs)

  allocation_id = aws_eip.nat[each.key].id
  subnet_id     = aws_subnet.public[each.key].id

  tags = { Name = "${var.name}-${each.key}" }

  # Terraform cannot see this dependency from the arguments above.
  depends_on = [aws_internet_gateway.this]
}
```

`aws_eip.nat[each.key]` picks the copy with the same name. The last line sets an order by hand, and lecture 9.2 explains when you need that.

```bash
terraform plan                                     # 1 NAT gateway
terraform plan -var="single_nat_gateway=false"     # 2 NAT gateways
```

**Read more:** [Conditional expressions](https://developer.hashicorp.com/terraform/language/expressions/conditionals) · [aws_nat_gateway](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/nat_gateway)

## 5.7 Chain your resources

**New term: chained for_each.** The copies of one resource decide the copies of the next.

Every private subnet needs its own route table, a route, and a link between the subnet and the table. You could give each of them the same map. It is better to connect them like the wagons of a train: change the first, and the others follow.

**Public: one route table, straight to the internet gateway**

```hcl
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "${var.name}-public" }
}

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

`for_each = aws_subnet.public` has no map and no list. The subnets themselves are the map: the key is the zone, and the value is the whole subnet.

**Private: one route table for each subnet, out through a NAT gateway**

```hcl
resource "aws_route_table" "private" {
  for_each = aws_subnet.private

  vpc_id = aws_vpc.this.id

  tags = { Name = "${var.name}-private-${each.key}" }
}

resource "aws_route" "private_nat" {
  for_each = aws_route_table.private

  route_table_id         = each.value.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[var.single_nat_gateway ? local.azs[0] : each.key].id
}

resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private[each.key].id
}
```

The chain is: subnets, then route tables, then routes. A subnet is public because of its route table, not because of its name.

**The last piece.** The finished lab also has an [S3 endpoint and outputs](../labs/05-network). The endpoint is free, and gives private subnets a direct path to S3. Add both, then build it:

```bash
terraform apply         # 19 to add
terraform output
```

The NAT gateway takes a minute or two. Then open the VPC in the console and look at its **Resource map**.

**Read more:** [Chaining for_each](https://developer.hashicorp.com/terraform/language/meta-arguments/for_each#chaining-for_each-between-resources) · [aws_route_table](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table) · [aws_vpc_endpoint](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_endpoint)

## 5.8 Recap and practice

**What you learned**

| You want | Use |
|---|---|
| The right order | References. Terraform finds the order by itself. |
| Identical copies, or one or none | `count` |
| Copies with names | `for_each` |
| A calculated value | A function |
| A new list or map | A `for` expression |
| One of two values | `condition ? a : b` |

**Your turn.** Your network from lecture 5.7 is running:

1. How many resources will a third zone add? Write down your guess.
2. Run `terraform plan -var="az_count=3"`. Don't apply.
3. Explain every line that starts with `#`. Why is there no second NAT gateway?
4. Now add `-var="single_nat_gateway=false"` too. What else appears, and what changes?
5. Run `terraform destroy`. The NAT gateway costs money.

<details>
<summary>Compare your answer</summary>

A third zone adds 6 resources: a public and a private subnet, one private route table with its route, and two associations. The S3 endpoint changes in place, because it lists every private route table.

</details>

**Finished code:** [labs/05-network](../labs/05-network)

**Next:** in module 6 you put servers into a network like this one, and learn to change them without downtime.

---

[← Module 4](04-state.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 6 →](06-control-changes.md)

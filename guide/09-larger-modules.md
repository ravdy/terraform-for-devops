[← Module 8](08-environments-and-quality.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 10 →](10-several-providers.md)

# Module 9: Larger modules, with a Kubernetes cluster

You learn to read and shape a big module. The example is a Kubernetes cluster on Amazon EKS.

**Code:** [capstone/modules/eks](../capstone/modules/eks) and [capstone/infra](../capstone/infra) · **Cost:** about $0.33 an hour from lecture 9.4 on, because `capstone/infra` also creates the web servers, the database and the order queue

You need [kubectl](https://kubernetes.io/docs/tasks/tools/) for lecture 9.4. If Kubernetes is new to you, these five words are enough for this course:

| Word | Meaning |
|---|---|
| **Cluster** | One Kubernetes installation. It keeps containers running. |
| **Control plane** | The brain of the cluster. On EKS, AWS runs it for you. |
| **Node** | A server that containers run on. Here it is an EC2 server. |
| **Pod** | The smallest thing Kubernetes runs, usually one container |
| **Add-on** | Software that the cluster itself needs, such as networking |

> New AWS accounts on the free plan can use only some services. Check that you can open EKS in the console before you start.

**Lectures**

- [9.1 Read provider documentation](#91-read-provider-documentation)
- [9.2 Hidden dependencies](#92-hidden-dependencies)
- [9.3 Flexible settings](#93-flexible-settings)
- [9.4 Use outputs outside Terraform](#94-use-outputs-outside-terraform)
- [9.5 Recap and practice](#95-recap-and-practice)

## 9.1 Read provider documentation

**New terms**

- **Provider schema:** the list of everything a resource accepts and gives back.
- **Computed attribute:** a value that AWS fills in, and you can only read.

An S3 bucket needed two lines. A Kubernetes cluster has dozens of settings. Nobody knows them by heart, and copying a block from a blog is a gamble. What you need is a way to read the documentation.

It is like the data sheet of a machine. You don't read it from start to end. You look for four things.

**Step 1. Open** [aws_eks_cluster](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_cluster) and answer these questions:

| Question | Where to look | For this resource |
|---|---|---|
| What must I set? | *Argument Reference*, marked Required | `name`, `role_arn` and the block `vpc_config` |
| What may I set? | The same list, marked Optional | `version`, `upgrade_policy` and many more |
| What do I get back? | *Attribute Reference* | `arn`, `endpoint`, `certificate_authority` |
| What would delete and rebuild it? | Look for *Forces new resource*, or similar words | `bootstrap_self_managed_addons`, for example |

The last question is the important one. **A wrong name on a bucket is annoying. A rebuilt cluster is an outage.** So look it up before you apply the first time. The page doesn't always say it. The plan does.

**Step 2. Ask Terraform itself.** The provider on your computer has the same list, for exactly your version:

```bash
cd labs/05-network      # from the top of the repository
terraform init
terraform providers schema -json > schema.json
terraform console
```

```text
> jsondecode(file("schema.json")).provider_schemas["registry.terraform.io/hashicorp/aws"].resource_schemas["aws_eks_cluster"].block.attributes["endpoint"]
```

The answer has `"computed" = true`, and no `optional` or `required`. So you can read `endpoint`, but not set it. The file is large, so give it some seconds, and delete it afterwards.

**Step 3. Compare with our module.** In [modules/eks/main.tf](../capstone/modules/eks/main.tf), find each setting in the documentation:

```hcl
resource "aws_eks_cluster" "this" {
  name                          = var.name
  version                       = var.kubernetes_version
  role_arn                      = aws_iam_role.cluster.arn
  bootstrap_self_managed_addons = false

  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = false
  }
```

**Three habits**

- Choose the documentation for the version you use. There is a menu at the top of the page.
- Read the example first, then the arguments you need.
- When you aren't sure what a change does, `terraform plan` tells you. Look for `# forces replacement`.

**Read more:** [aws_eks_cluster](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_cluster) · [providers schema](https://developer.hashicorp.com/terraform/cli/commands/providers/schema)

## 9.2 Hidden dependencies

**New term: depends_on.** Tells Terraform about an order that it can't see.

You learned in lecture 5.1 that Terraform finds the order from your references. Now we have a problem. The cluster needs a role, and the role needs permissions. The cluster refers to the role. Nobody refers to the permissions.

```mermaid
flowchart LR
  cluster[Cluster] -->|reference| role[IAM role]
  permissions[Permissions of the role] -->|reference| role
  cluster -. nobody says this .-> permissions
```

So Terraform may create the cluster first. AWS then says that the role isn't allowed to do its work. It is worse when you destroy: the permissions can go first, and the cluster can't clean up after itself.

You say it yourself:

```hcl
  depends_on = [aws_iam_role_policy_attachment.cluster]
```

Read it as: create me after this one, and delete me before it.

**Now a longer example.** A new node can't become ready without pod networking, which is an add-on. But DNS runs as ordinary pods, so it needs a node first:

```mermaid
flowchart LR
  c[Cluster] --> a["Network add-on<br/>and two others"] --> n[Nodes] --> d[DNS add-on]
```

From the node group:

```hcl
  # Nodes need their permissions and pod networking before they can join.
  depends_on = [
    aws_iam_role_policy_attachment.node,
    aws_eks_addon.before_nodes,
  ]
```

From the DNS add-on:

```hcl
  depends_on = [aws_eks_node_group.default]
```

**An output can have it too.** This one makes everybody who uses the cluster's name wait until the cluster can run pods:

```hcl
output "cluster_name" {
  description = "Name of the EKS cluster"
  value       = aws_eks_cluster.this.name

  # Anyone who uses this output waits until the cluster can run pods.
  depends_on = [
    aws_eks_node_group.default,
    aws_eks_addon.coredns,
    aws_eks_access_policy_association.admin,
  ]
}
```

**Use a reference whenever you can.** `depends_on` is for the rest, and always deserves a comment. Be careful with it on a whole module: Terraform then waits for everything, and can show more changes than needed.

**Try it.** Search for it in the modules you already know. Can you explain each one?

```bash
grep -rn -B2 -A4 "depends_on" capstone/modules/vpc capstone/modules/web
```

**Read more:** [depends_on](https://developer.hashicorp.com/terraform/language/meta-arguments/depends_on)

## 9.3 Flexible settings

**New term: optional attribute.** A part of an object that callers may leave out.

In lecture 3.7 you put related settings into one object. But whoever used it had to give every part. For the nodes that means: server type, minimum, desired and maximum, even when you only want to change one of them.

A pizza order works differently. You say "large", and everything you don't mention is standard. From [modules/eks/variables.tf](../capstone/modules/eks/variables.tf):

```hcl
variable "node_group" {
  description = "Worker node settings"
  type = object({
    instance_types = optional(list(string), ["t3.medium"])
    min            = optional(number, 2)
    desired        = optional(number, 2)
    max            = optional(number, 4)
  })
  default = {}
}
```

- `optional(number, 2)` means: you may give a number, and otherwise it is 2.
- `default = {}` lets you leave out the whole object. Every part then takes its own default.

**Try it.** You need no AWS account for this. Create `practice/09-optional/main.tf`:

```hcl
variable "node_group" {
  type = object({
    instance_types = optional(list(string), ["t3.medium"])
    min            = optional(number, 2)
    desired        = optional(number, 2)
    max            = optional(number, 4)
  })
  default = {}
}

output "node_group" {
  value = var.node_group
}
```

```bash
terraform init
terraform plan
terraform plan -var='node_group={max=6}'
```

The first plan shows all four defaults. In the second one only `max` differs.

**What happens without a default?** With `optional(number)` alone, the value is `null`, which means not set.

**Be careful with spelling.** If you write `maximum=6`, Terraform ignores it, because objects drop parts that they don't know. Look at the plan.

**Read more:** [Optional attributes](https://developer.hashicorp.com/terraform/language/expressions/type-constraints#optional-object-type-attributes)

## 9.4 Use outputs outside Terraform

**New terms**

- **Raw output:** one value as plain text, for the command line.
- **JSON output:** values in a form that other programs can read.

Terraform knows the name of the cluster. But you want to use `kubectl`, and it knows nothing about Terraform. You could copy the name by hand. Or you let one tool hand it to the other.

**Step 1. Enter who you are.** Find your two values:

```bash
aws sts get-caller-identity --query Arn --output text
curl https://checkip.amazonaws.com
```

Enter them at the end of `capstone/infra/envs/dev.tfvars`. Add `/32` to the internet address, which means exactly this one address:

```hcl
cluster_admin_arns = ["arn:aws:iam::111122223333:user/admin"]
api_allowed_cidrs  = ["203.0.113.10/32"]
```

If the first command shows an `assumed-role`, use the ARN of the IAM role behind it, which you find in the IAM console.

> These are your own details. Keep them out of a public repository.

**Step 2. Build it.** If you haven't entered your state bucket yet, do that first, as in [lecture 8.1](08-environments-and-quality.md#81-dev-and-prod-from-the-same-code).

```bash
cd capstone/infra       # from the top of the repository
terraform init -reconfigure -backend-config=envs/dev.backend.hcl
terraform apply -var-file=envs/dev.tfvars      # about 80 to add
```

This takes 15 to 20 minutes. Use the time to read the plan. A warning from the check is normal now, because the web servers are still starting.

**Step 3. Compare the three forms**

```bash
terraform output cluster_name          # with quotes, for people
terraform output -raw cluster_name     # plain text, for commands
terraform output -json orders          # everything about the orders, for programs
```

`-raw` works for a single text, number or true/false value. For lists and objects, use `-json`.

**Step 4. Connect kubectl**

```bash
aws eks update-kubeconfig --region us-east-1 --name "$(terraform output -raw cluster_name)"
kubectl get nodes                  # two nodes, both Ready
kubectl get pods -n kube-system    # the add-ons
```

| Problem | Likely reason |
|---|---|
| kubectl waits, then times out | Your internet address changed. Update `api_allowed_cidrs` and apply again. |
| `Unauthorized`, or it asks for credentials | The ARN in `cluster_admin_arns` isn't yours, or your sign-in has expired |

**Sensitive outputs are hidden only on the screen.** `-raw` and `-json` print them in full, so be careful in scripts that write logs.

**If you are stopping here,** destroy it, because it costs money by the hour:

```bash
terraform destroy -var-file=envs/dev.tfvars
```

**Read more:** [output command](https://developer.hashicorp.com/terraform/cli/commands/output) · [Connect kubectl to EKS](https://docs.aws.amazon.com/eks/latest/userguide/create-kubeconfig.html)

## 9.5 Recap and practice

**What you learned**

- The provider documentation tells you what is required, what you get back, and what forces a rebuild.
- `depends_on` adds an order that no reference shows.
- `optional` gives each part of an object its own default.
- `terraform output -raw` and `-json` feed other tools.

**Your turn.** Give production larger nodes, and change only the inputs. You only plan here, so nothing is created:

1. Connect to the prod state, as in lecture 8.1.
2. Run a plan for prod, and find the node group. Which server type does it use, and how many?
3. In `envs/prod.tfvars`, change the type to `m7i.xlarge` and the maximum to 12.
4. Plan again, and check the four values.
5. Now delete the line `max` from `node_group`, and plan once more. Which value do you expect? What does AWS think of it?
6. Undo your changes with `git checkout -- envs/prod.tfvars`, and go back to dev.

<details>
<summary>Compare your answer</summary>

```bash
terraform init -reconfigure -backend-config=envs/prod.backend.hcl
terraform plan -var-file=envs/prod.tfvars
```

At first it is `m7i.large`, with 3 nodes and at most 9. Without the line, `max` falls back to the module's default, which is 4. That still works with 3 nodes. If you wanted 6 nodes, it would be a mistake: the default doesn't know about your other values. A validation rule could catch it.

If you had entered your own details in `prod.tfvars`, `git checkout` removes them too.

</details>

**Good to know:** on a cluster that is already running, a new server type replaces the node group. `create_before_destroy` in the module makes sure that the new nodes come first.

**Next:** in module 10 you use Terraform to install software on this cluster.

---

[← Module 8](08-environments-and-quality.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 10 →](10-several-providers.md)

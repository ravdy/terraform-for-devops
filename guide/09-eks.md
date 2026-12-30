[← Module 8](08-environments-and-quality.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 10 →](10-app-on-kubernetes.md)

# Module 9: Kubernetes on EKS

You create a Kubernetes cluster and connect to it with kubectl.

**Code:** [capstone/modules/eks](../capstone/modules/eks) and [capstone/infra](../capstone/infra) · **Cost:** about $0.30 an hour, because `capstone/infra` also creates the back office servers, the database and the order queue

> New AWS accounts on the free plan can use only some services. Check that you can open EKS in the console before you start.

**Lectures**

- [9.1 Kubernetes in ten minutes](#91-kubernetes-in-ten-minutes)
- [9.2 What EKS needs](#92-what-eks-needs)
- [9.3 Create the cluster](#93-create-the-cluster)
- [9.4 Nodes and add-ons](#94-nodes-and-add-ons)
- [9.5 Connect with kubectl](#95-connect-with-kubectl)

## 9.1 Kubernetes in ten minutes

**New idea: Pod.** The smallest thing that Kubernetes runs.

Kubernetes keeps containers running. You describe the result, as with Terraform, but Kubernetes never stops checking.

| Word | Meaning |
|---|---|
| **Cluster** | One Kubernetes installation |
| **Control plane** | The brain. It makes decisions and remembers what you asked for. |
| **Node** | A server that your containers run on |
| **Pod** | Usually one running container. Pods come and go. |
| **Deployment** | Looks after a group of identical pods, and replaces old ones when you release a new version |
| **Service** | One steady address for a group of pods |
| **Ingress** | Sends web requests to a Service. On AWS it becomes a load balancer. |
| **Namespace** | A folder that keeps things apart inside a cluster |
| **kubectl** | The command-line tool for Kubernetes |

Compare it with module 6:

```text
Module 6:     load balancer -> target group -> server
Kubernetes:   load balancer -> Ingress rule -> Service -> pod
```

**Install kubectl** from the [Kubernetes install page](https://kubernetes.io/docs/tasks/tools/), then check it:

```bash
kubectl version --client
```

kubectl should be within one minor version of the cluster, which is 1.36.

**Read more:** [Kubernetes concepts](https://kubernetes.io/docs/concepts/)

## 9.2 What EKS needs

**New idea: control plane.** The brain of the cluster, run by AWS.

AWS runs the control plane. You bring the nodes. We use a **managed node group**: EC2 servers in your account that EKS creates, connects and updates.

| Step | What we build | Why |
|---|---|---|
| 1 | Network | The nodes go in the private subnets |
| 2 | Two IAM roles | One for the control plane, and one for the nodes |
| 3 | Cluster | The control plane itself |
| 4 | Access entries | Which people may use it |
| 5 | Node group | The servers that run pods |
| 6 | Add-ons | Pod networking, network rules, DNS and pod permissions |

**EKS Auto Mode** is another choice. AWS then looks after the nodes, networking and load balancers too, and it costs a bit more. We use node groups so that you see every part.

**Read more:** [What is Amazon EKS?](https://docs.aws.amazon.com/eks/latest/userguide/what-is-eks.html)

## 9.3 Create the cluster

**New idea: API endpoint.** The address that kubectl talks to.

From [modules/eks/main.tf](../capstone/modules/eks/main.tf):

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

  vpc_config {
    subnet_ids              = var.subnet_ids
    endpoint_private_access = true
    endpoint_public_access  = true
    public_access_cidrs     = var.public_access_cidrs
  }

  upgrade_policy {
    support_type = "STANDARD"
  }

  depends_on = [aws_iam_role_policy_attachment.cluster]
}
```

| Setting | Why |
|---|---|
| `version` | Always set it yourself. We use 1.36, so that you can practice an upgrade in lecture 13.4. |
| `public_access_cidrs` | Only these addresses can reach the cluster from the internet. Enter only yours. |
| `support_type = "STANDARD"` | Avoids extended support, where the control plane costs six times as much. When standard support ends, AWS upgrades the cluster. |
| `depends_on` | The role needs its permissions before the cluster exists, and until the cluster is gone |

**Read more:** [aws_eks_cluster](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_cluster) · [EKS versions](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html)

## 9.4 Nodes and add-ons

**New idea: managed node group.** EC2 workers that EKS looks after.

```hcl
resource "aws_eks_node_group" "default" {
  cluster_name           = aws_eks_cluster.this.name
  node_group_name_prefix = "default-"
  node_role_arn          = aws_iam_role.node.arn
  subnet_ids             = var.subnet_ids
  ami_type               = "AL2023_x86_64_STANDARD"
  instance_types         = var.node_group.instance_types
  version                = var.kubernetes_version

  scaling_config {
    min_size     = var.node_group.min
    desired_size = var.node_group.desired
    max_size     = var.node_group.max
  }

  update_config {
    max_unavailable = 1
  }

  lifecycle {
    create_before_destroy = true
    ignore_changes        = [scaling_config[0].desired_size]
  }

  # Nodes need their permissions and pod networking before they can join.
  depends_on = [
    aws_iam_role_policy_attachment.node,
    aws_eks_addon.before_nodes,
  ]
}
```

**Ask EKS for the add-on versions that fit the cluster:**

```hcl
data "aws_eks_addon_version" "this" {
  for_each = toset(["vpc-cni", "kube-proxy", "eks-pod-identity-agent", "coredns"])

  addon_name         = each.value
  kubernetes_version = aws_eks_cluster.this.version
}
```

**The order matters**

```mermaid
flowchart LR
  c[Cluster] --> a["vpc-cni<br/>kube-proxy<br/>pod identity agent"] --> n[Nodes] --> d[CoreDNS]
```

| Add-on | Job | When |
|---|---|---|
| `vpc-cni` | Gives every pod a network address | Before the nodes. Without it, a node can't become ready. |
| `kube-proxy` | Handles the network rules on each node | Before the nodes |
| `eks-pod-identity-agent` | Gives pods AWS permissions | Before the nodes |
| `coredns` | Lets pods find each other by name | After the nodes, because it runs as ordinary pods |

**Read more:** [aws_eks_node_group](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_node_group) · [aws_eks_addon](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_addon)

## 9.5 Connect with kubectl

**New idea: access entry.** Who may use the cluster.

**Step 1. Find your two personal values**

```bash
aws sts get-caller-identity --query Arn --output text
curl https://checkip.amazonaws.com
```

**Step 2. Enter them** at the end of `capstone/infra/envs/dev.tfvars`. Add `/32` to the internet address, which means exactly this one address:

```hcl
cluster_admin_arns = ["arn:aws:iam::111122223333:user/admin"]
api_allowed_cidrs  = ["203.0.113.10/32"]
```

If the first command shows an `assumed-role`, use the ARN of the IAM role behind it, which you find in the IAM console.

> These are your own details. Keep them out of a public repository.

**Step 3. Apply.** If you haven't entered your state bucket yet, do that first, as in [lecture 8.1](08-environments-and-quality.md#81-dev-and-prod-from-the-same-code).

```bash
cd capstone/infra       # from the top of the repository
terraform init -backend-config=envs/dev.backend.hcl
terraform apply -var-file=envs/dev.tfvars
```

This takes 15 to 20 minutes.

**Step 4. Connect**

```bash
aws eks update-kubeconfig --name tfcourse-dev --region us-east-1
kubectl get nodes                  # two nodes, both Ready
kubectl get pods -n kube-system    # the add-ons
```

| Problem | Likely reason |
|---|---|
| kubectl waits, then times out | Your internet address changed. Update `api_allowed_cidrs` and apply again. |
| `Unauthorized`, or it asks for credentials | The ARN in `cluster_admin_arns` isn't yours, or your sign-in has expired |

**If you are stopping here,** destroy it, because it costs money by the hour:

```bash
terraform destroy -var-file=envs/dev.tfvars
```

**Read more:** [aws_eks_access_entry](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_access_entry) · [Connect kubectl to EKS](https://docs.aws.amazon.com/eks/latest/userguide/create-kubeconfig.html)

---

[← Module 8](08-environments-and-quality.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 10 →](10-app-on-kubernetes.md)

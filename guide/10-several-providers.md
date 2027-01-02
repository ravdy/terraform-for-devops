[← Module 9](09-larger-modules.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 11 →](11-safe-data.md)

# Module 10: Several providers in one project

You use the AWS, Kubernetes and Helm providers together, and put the store's website on your cluster.

**Code:** [capstone/platform](../capstone/platform) and [modules/pod-identity](../capstone/modules/pod-identity) · **Cost:** about $0.03 an hour more, for a second load balancer

**Before you start:** `capstone/infra` must be running, as in [lecture 9.4](09-larger-modules.md#94-use-outputs-outside-terraform).

**Lectures**

- [10.1 Split state into layers](#101-split-state-into-layers)
- [10.2 Set up a provider from live data](#102-set-up-a-provider-from-live-data)
- [10.3 Reuse one module for every app](#103-reuse-one-module-for-every-app)
- [10.4 Install software with Terraform](#104-install-software-with-terraform)
- [10.5 Upload a folder](#105-upload-a-folder)
- [10.6 Roll out on change](#106-roll-out-on-change)
- [10.7 Destroy in the right order](#107-destroy-in-the-right-order)
- [10.8 Recap and practice](#108-recap-and-practice)

## 10.1 Split state into layers

**New terms**

- **Layer:** a project with its own state, which builds on another one.
- **terraform_remote_state:** a data source that reads the outputs of another project.

Everything could go in one big project. But then changing a sentence on the website would plan the network, the database and the cluster too. It would be slow, and one mistake could hit everything.

A house has layers as well. You don't touch the foundation when you paint a wall. So we make a second project, `platform`, on top of `infra`:

| | `infra` | `platform` |
|---|---|---|
| Holds | Network, cluster, database | Software on the cluster |
| Changes | Rarely | Often |
| State | `dev/infra.tfstate` | `dev/platform.tfstate` |

There is a technical reason too. The Kubernetes provider needs a cluster to talk to, so the cluster has to exist first.

**How does `platform` find the cluster?** It reads the outputs of `infra`. From [providers.tf](../capstone/platform/providers.tf):

```hcl
data "terraform_remote_state" "infra" {
  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "${var.environment}/infra.tfstate"
    region = var.region
  }
}

locals {
  infra = data.terraform_remote_state.infra.outputs
}
```

Now `local.infra.cluster_name` is the cluster's name.

**Try it**

```bash
cd capstone/infra       # from the top of the repository
terraform output        # this is everything that other layers can see

cd ../platform
terraform init -backend-config=envs/dev.backend.hcl
terraform console -plan -var-file=envs/dev.tfvars
```

```text
> local.infra.cluster_name
"tfcourse-dev"
```

`-plan` lets the console read data sources before your first apply.

**Two warnings**

- Whoever reads these outputs can read the whole state file. Between teams, share values in another way, such as AWS Parameter Store.
- If you rename an output in `infra`, `platform` breaks. An output is a promise.

**Read more:** [terraform_remote_state](https://developer.hashicorp.com/terraform/language/state/remote-state-data)

## 10.2 Set up a provider from live data

**New term: exec authentication.** The provider runs a command to get a fresh token when it needs one.

You set up the AWS provider with one word, the Region. The Kubernetes provider needs three things: the address of the cluster, its certificate, and a way to sign in. Nobody wants to type these by hand. They are different for every cluster.

So we ask AWS. From [providers.tf](../capstone/platform/providers.tf):

```hcl
data "aws_eks_cluster" "this" {
  name = local.infra.cluster_name
}
```

**And the sign-in?** You could put a token in the code. But a token for EKS works for only 15 minutes, and it has no place in a file. It is like a hotel key card that you get new at the desk each time:

```hcl
  eks_auth = {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", local.infra.cluster_name, "--region", var.region]
  }
```

Both providers use the same values:

```hcl
provider "kubernetes" {
  host                   = data.aws_eks_cluster.this.endpoint
  cluster_ca_certificate = local.cluster_ca

  exec {
    api_version = local.eks_auth.api_version
    command     = local.eks_auth.command
    args        = local.eks_auth.args
  }
}

provider "helm" {
  kubernetes = {
    host                   = data.aws_eks_cluster.this.endpoint
    cluster_ca_certificate = local.cluster_ca
    exec                   = local.eks_auth
  }
}
```

Look closely: `exec {` is a block in one provider, and `exec =` is an argument in the other. In older examples of Helm you see `kubernetes {` as well. That changed in version 3 of the Helm provider.

**Test the sign-in** by running the same command yourself. You should see JSON with a token. Don't share it:

```bash
aws eks get-token --cluster-name tfcourse-dev --region us-east-1
```

**This is the reason for two layers.** A provider needs its settings before it can plan. If the cluster and its content were in one project, Terraform would have to know the address of a cluster that doesn't exist yet.

**Read more:** [Provider configuration](https://developer.hashicorp.com/terraform/language/block/provider) · [Kubernetes provider](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs) · [Helm provider](https://registry.terraform.io/providers/hashicorp/helm/latest/docs)

## 10.3 Reuse one module for every app

**New term: policy as an input.** The caller decides what is allowed, and the module does the rest.

Three programs on our cluster need AWS permissions: one reads web pages from S3, one creates load balancers, and one reads a database password. Each needs its own role. The role, the policy and the connection to the cluster are always built the same way. Only the permissions differ.

First, how does a pod get a role? On EKS this is called **Pod Identity**. A pod runs under a name, its **service account**, and AWS connects that name to an IAM role. There are no keys anywhere, and other pods get nothing.

**The module.** From [modules/pod-identity](../capstone/modules/pod-identity/main.tf):

```hcl
resource "aws_iam_policy" "this" {
  name_prefix = "${var.name}-"
  policy      = var.policy_json
}
```

```hcl
resource "aws_eks_pod_identity_association" "this" {
  cluster_name    = var.cluster_name
  namespace       = var.namespace
  service_account = var.service_account
  role_arn        = aws_iam_role.this.arn

  depends_on = [aws_iam_role_policy_attachment.this]
}
```

It never asks what the app does. It takes a policy as text, and gives back a role that is ready to use.

**The caller** writes the policy with the data source from lecture 6.3. From [app.tf](../capstone/platform/app.tf):

```hcl
data "aws_iam_policy_document" "read_site" {
  statement {
    actions   = ["s3:ListBucket"]
    resources = [local.infra.site_bucket.arn]
  }

  statement {
    actions   = ["s3:GetObject"]
    resources = ["${local.infra.site_bucket.arn}/site/*"]
  }
}

module "store_identity" {
  source = "../modules/pod-identity"

  cluster_name    = local.infra.cluster_name
  name            = "tfcourse-${var.environment}-store"
  namespace       = "store"
  service_account = "store"
  policy_json     = data.aws_iam_policy_document.read_site.json
}
```

This app may list one bucket and read the files under `site/`, and nothing else.

**Try it.** Find the other two calls of the module. What may each of them do?

```bash
grep -rn -A8 "modules/pod-identity" capstone/platform      # from the top of the repository
```

**Remember the idea:** when several callers need the same thing except for one part, make that part an input.

**Read more:** [aws_eks_pod_identity_association](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_pod_identity_association) · [EKS Pod Identity](https://docs.aws.amazon.com/eks/latest/userguide/pod-identities.html)

## 10.4 Install software with Terraform

**New terms**

- **Helm chart:** a package of Kubernetes software.
- **helm_release:** a resource that installs a chart.
- **yamlencode:** a function that turns Terraform values into YAML.

The cluster needs a program that creates load balancers, the AWS Load Balancer Controller. You could install it by hand with the `helm` command. But then it isn't in your code, and nobody knows which version runs or with which settings.

With Terraform it is a resource like any other. From [load_balancer_controller.tf](../capstone/platform/load_balancer_controller.tf):

```hcl
resource "helm_release" "lbc" {
  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = "3.8.0"
  namespace  = "kube-system"

  values = [yamlencode({
    clusterName = local.infra.cluster_name
    region      = var.region
    vpcId       = local.infra.vpc_id
    serviceAccount = {
      create = true
      name   = module.lbc_identity.service_account
    }
  })]
}
```

- `version`: always set it, as for every module and provider.
- `yamlencode`: charts take their settings in YAML, where one wrong space breaks everything. The function gets the spaces right for you.
- The name of the service account comes from the module. This reference makes sure that the permissions exist before the program starts.

You don't have to install the `helm` command. The provider does the work.

**Try the function.** No AWS account is needed:

```bash
terraform console
```

```text
> yamlencode({ serviceAccount = { create = true, name = "test" } })
```

**Now install everything in this layer.** You look at the other parts in the next lectures:

```bash
cd capstone/platform    # from the top of the repository
terraform apply -var-file=envs/dev.tfvars      # 17 to add
kubectl get deployment -n kube-system aws-load-balancer-controller    # READY 2/2
```

If you didn't run `init` in lecture 10.1, do that first. An older video may show 15 to add. Since then, the module from lecture 10.3 waits 20 seconds after it connects a role, so that new pods always find their permissions. That wait is a resource of its own, and the module is used twice here.

> The permissions of this program are in `lbc_iam_policy.json`, from the same release as the chart. When you upgrade one, upgrade both.

**Read more:** [helm_release](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) · [yamlencode](https://developer.hashicorp.com/terraform/language/functions/yamlencode)

## 10.5 Upload a folder

**New terms**

- **fileset:** a function that lists the files in a folder.
- **File hash:** a fingerprint of a file. If one letter changes, the fingerprint changes.

Your website is a folder of files, and tomorrow there is one more. Should you write a new resource for each page? You know the answer: `for_each`. But where does the list come from? You let Terraform look in the folder.

From [app.tf](../capstone/platform/app.tf):

```hcl
  site_files = fileset("${path.module}/site", "**")
```

```hcl
resource "aws_s3_object" "site" {
  for_each = local.site_files

  bucket       = local.infra.site_bucket.name
  key          = "site/${each.value}"
  source       = "${path.module}/site/${each.value}"
  source_hash  = filesha256("${path.module}/site/${each.value}")
  content_type = "text/html"
}
```

`**` means: every file, in subfolders too.

**Why the hash?** `source` is only a file name. If you change the text inside, the name stays the same, and Terraform sees no difference. The fingerprint does change, so the file is uploaded again.

**Try it.** This works without the cluster:

```bash
cd capstone/platform    # from the top of the repository
terraform console -var-file=envs/dev.tfvars
```

```text
> fileset("site", "**")
> filesha256("site/index.html")
```

Leave the console, add a space somewhere in `site/index.html`, and ask for the hash again. Then plan:

```bash
terraform plan -var-file=envs/dev.tfvars
```

The page is updated, and so is something else. That is the next lecture. Don't apply yet.

**When not to do this:** for thousands of files, use `aws s3 sync` in your pipeline. Every file is a resource, and a slow plan helps nobody.

**Read more:** [fileset](https://developer.hashicorp.com/terraform/language/functions/fileset) · [filesha256](https://developer.hashicorp.com/terraform/language/functions/filesha256) · [aws_s3_object](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_object)

## 10.6 Roll out on change

**New term: hash trigger.** A fingerprint in a resource, so that a changed file changes the resource too.

The pods copy the pages from S3 when they start. After that they never look again. So you upload a new page, Terraform says that all is well, and visitors still see the old one.

Kubernetes replaces pods when their description changes. So we write the fingerprint of the pages into the description, like a new date on a poster:

```hcl
  # Changes whenever any page changes, which makes Kubernetes roll the pods.
  site_hash = sha256(join("", [for f in local.site_files : filesha256("${path.module}/site/${f}")]))
```

Read it from the inside out: a fingerprint of every page, joined to one long text, and one fingerprint of that. Then it goes into the Deployment, which is the Kubernetes object that looks after the pods:

```hcl
        annotations = { "tfcourse/site-hash" = local.site_hash }
```

An annotation is a note. Kubernetes doesn't care what it says, only that it has changed.

**Try it.** Change a sentence in `site/index.html`, and plan:

```bash
cd capstone/platform    # from the top of the repository
terraform plan -var-file=envs/dev.tfvars      # 0 to add, 2 to change
terraform apply -var-file=envs/dev.tfvars
kubectl rollout status deployment/store -n store
terraform output store_url
```

Open the address, and you see your sentence. Kubernetes replaced the pods one after another, so the site was never down. The product list stays empty until you add the order service in module 11.

**If a pod doesn't start**

```bash
kubectl get pods -n store
kubectl describe pod POD_NAME -n store
kubectl logs POD_NAME -n store -c fetch-site      # the part that copies the pages
```

You will see the same idea again in lecture 11.7, for a Lambda function.

**Read more:** [kubernetes_deployment_v1](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/deployment_v1) · [sha256](https://developer.hashicorp.com/terraform/language/functions/sha256)

## 10.7 Destroy in the right order

**New term: destroy-time dependency.** Something that must stay until another thing is gone.

There is a load balancer in your account that isn't in your state. Who made it? The controller did. Terraform created an **Ingress**, a Kubernetes object that says "send web traffic to this app". The controller saw it, and created a real load balancer.

```mermaid
flowchart LR
  tf[Terraform] -->|creates| ing[Ingress] --> ctl[Controller] -->|creates| alb[Load balancer]
```

Now think about destroy. If Terraform removes the controller first, nobody is left to delete the load balancer. It stays, costs money, and blocks the deletion of your network. Don't send the cleaner home before the room is clean.

Two lines at the end of the Ingress prevent it. From [app.tf](../capstone/platform/app.tf):

```hcl
  wait_for_load_balancer = true

  # On destroy, the controller must outlive the Ingress so it can delete the load balancer.
  depends_on = [helm_release.lbc]
```

`depends_on` works in both directions: **created after, destroyed before.** No reference shows this, because the Ingress works with the controller but never names it.

**Watch it happen**

```bash
cd capstone/platform    # from the top of the repository
terraform state list | grep -E 'lbc$|ingress'        # the controller and the Ingress, but no load balancer
aws elbv2 describe-load-balancers --region us-east-1 --query "LoadBalancers[].LoadBalancerName" --output text
terraform destroy -var-file=envs/dev.tfvars
```

Watch the order in the output: the Ingress goes first, and `helm_release.lbc` later. Run the `aws` command again. The load balancer whose name starts with `k8s-` is gone, and only the one of the web servers is left.

**The same rule holds between layers.** Always destroy `platform` before `infra`. If you are stopping here:

```bash
cd ../infra
terraform destroy -var-file=envs/dev.tfvars
```

If you go on, apply `platform` again.

**Read more:** [depends_on](https://developer.hashicorp.com/terraform/language/meta-arguments/depends_on) · [kubernetes_ingress_v1](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/ingress_v1) · [Controller documentation](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/)

## 10.8 Recap and practice

**What you learned**

- Layers have their own state, and read each other's outputs.
- A provider can get its settings from a data source, and its sign-in from a command.
- A module can take a policy as an input.
- `fileset` finds files, and a hash shows that they have changed.
- `depends_on` also decides what is destroyed first.

**Your turn.** Add a new page to the site, and make the pods roll out by themselves:

1. Create `capstone/platform/site/about.html` with a heading and a sentence.
2. Predict: how many resources are added, and how many change? Then plan and apply.
3. Open `/about.html` in your browser.
4. Change the sentence, and apply again. How long does it take until you see it?
5. Delete the page, and apply. What does the plan say now?

You don't need to change any `.tf` file.

<details>
<summary>Compare your answer</summary>

| Step | Plan |
|---|---|
| New page | 1 to add, 1 to change: the file, and the Deployment with its new hash |
| Changed page | 0 to add, 2 to change |
| Deleted page | 0 to add, 1 to change, 1 to destroy |

</details>

**Next:** in module 11 the store gets its data: a database, a queue and a function.

---

[← Module 9](09-larger-modules.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 11 →](11-safe-data.md)

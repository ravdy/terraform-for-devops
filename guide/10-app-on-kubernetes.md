[← Module 9](09-eks.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 11 →](11-database-secrets-images.md)

# Module 10: Run an app on the cluster

You run an app on Kubernetes that reads its pages from S3 and is open to the internet.

**Code:** [capstone/platform](../capstone/platform) · **Cost:** about $0.03 an hour more, for a second load balancer

**Before you start:** `capstone/infra` must be running, as in [lecture 9.5](09-eks.md#95-connect-with-kubectl).

**Lectures**

- [10.1 Why the app gets its own state](#101-why-the-app-gets-its-own-state)
- [10.2 The Kubernetes and Helm providers](#102-the-kubernetes-and-helm-providers)
- [10.3 Give pods AWS permissions](#103-give-pods-aws-permissions)
- [10.4 Install the load balancer controller](#104-install-the-load-balancer-controller)
- [10.5 Deploy the app](#105-deploy-the-app)
- [10.6 Open it to the internet](#106-open-it-to-the-internet)

## 10.1 Why the app gets its own state

**New idea: remote state sharing.** Reading another project's outputs.

The app is in a second project, `platform`, with its own state. There are three reasons:

- **Technical:** Terraform needs the cluster's address before it can manage things inside it. The cluster has to exist first.
- **Risk:** the app changes often, and the network rarely does. A small change to a page shouldn't plan the whole network.
- **People:** one team often looks after the cluster, and others use it.

`platform` reads the outputs of `infra`. From [providers.tf](../capstone/platform/providers.tf):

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

Now `local.infra.cluster_name` is the cluster's name. See everything that infra shares:

```bash
cd capstone/infra       # from the top of the repository
terraform output
```

To read these outputs you need permission to read the whole state file, which can include secrets. Between teams, share values in another way, such as AWS Parameter Store.

**Read more:** [terraform_remote_state](https://developer.hashicorp.com/terraform/language/state/remote-state-data)

## 10.2 The Kubernetes and Helm providers

**New idea: Helm chart.** A package of Kubernetes objects.

| Provider | We use it for |
|---|---|
| `aws` | AWS resources |
| `kubernetes` | Our own app |
| `helm` | Software that other people packaged |

Both new providers need the cluster's address, its certificate and a way to sign in. The sign-in is a command that they run whenever they need a fresh token, so no token is stored in state:

```hcl
  eks_auth = {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", local.infra.cluster_name, "--region", var.region]
  }
```

```hcl
provider "helm" {
  kubernetes = {
    host                   = data.aws_eks_cluster.this.endpoint
    cluster_ca_certificate = local.cluster_ca
    exec                   = local.eks_auth
  }
}
```

In older examples you may see `kubernetes {` without the equals sign. That changed in version 3 of the Helm provider.

You don't need to install the `helm` command. The provider does the work.

**Read more:** [Helm provider](https://registry.terraform.io/providers/hashicorp/helm/latest/docs) · [Kubernetes provider](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs)

## 10.3 Give pods AWS permissions

**New idea: Pod Identity.** An IAM role for one app only.

| Way to give a pod permission | Problem |
|---|---|
| Put an access key in the container | Keys leak |
| Give the permission to the node | Every pod on that node gets it |
| **Pod Identity** | None of these. Only one app gets it, with temporary credentials. |

A pod runs under a name called a **service account**. Pod Identity connects that name to an IAM role. From [modules/pod-identity](../capstone/modules/pod-identity/main.tf):

```hcl
resource "aws_eks_pod_identity_association" "this" {
  cluster_name    = var.cluster_name
  namespace       = var.namespace
  service_account = var.service_account
  role_arn        = aws_iam_role.this.arn

  depends_on = [aws_iam_role_policy_attachment.this]
}
```

Our app may list one bucket and read the files under `site/`, and nothing else. This is called **least privilege**. From [app.tf](../capstone/platform/app.tf):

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
```

In older projects you will see **IRSA** (IAM roles for service accounts), which solves the same problem in a more complicated way.

**Read more:** [aws_eks_pod_identity_association](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_pod_identity_association) · [EKS Pod Identity](https://docs.aws.amazon.com/eks/latest/userguide/pod-identities.html)

## 10.4 Install the load balancer controller

**New idea: controller.** Software that watches the cluster and acts.

The AWS Load Balancer Controller watches for Ingress objects. When it sees one, it creates a real load balancer in AWS. From [load_balancer_controller.tf](../capstone/platform/load_balancer_controller.tf):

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

- `yamlencode` turns a Terraform map into YAML, so you can't get the spacing wrong.
- The service account's name comes from the module. That makes a dependency, so the permissions exist before the controller starts.
- The permissions are in `lbc_iam_policy.json`, from the same release as the chart. When you upgrade one, upgrade both.

You apply all of `platform` in lecture 10.6. After that, check the controller:

```bash
kubectl get deployment -n kube-system aws-load-balancer-controller    # READY 2/2
```

**Read more:** [helm_release](https://registry.terraform.io/providers/hashicorp/helm/latest/docs/resources/release) · [yamlencode](https://developer.hashicorp.com/terraform/language/functions/yamlencode) · [Controller documentation](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/)

## 10.5 Deploy the app

**New idea: rolling update.** Replacing pods gradually, with no downtime.

The app is called `store`. All of it is in [app.tf](../capstone/platform/app.tf).

**1. Upload the pages.** `fileset` finds every file in the `site` folder. `source_hash` is a fingerprint, so a changed file is uploaded again:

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

**2. Copy them into the pod.** The init container runs first, copies the pages from S3, and stops. It has no key or password, because it uses Pod Identity:

```hcl
        init_container {
          name  = "fetch-site"
          image = "public.ecr.aws/aws-cli/aws-cli:latest"
          args  = ["s3", "sync", "s3://${local.infra.site_bucket.name}/site", "/site"]

          volume_mount {
            name       = "site"
            mount_path = "/site"
          }
        }
```

**3. Serve them.** The main container is nginx. Its readiness probe asks for the home page, and the pod gets no visitors until that works.

**4. Roll the pods when a page changes.** The pod has a hash of all the pages as an annotation. A new page gives a new hash, and Kubernetes then replaces the pods one after another:

```hcl
        annotations = { "tfcourse/site-hash" = local.site_hash }
```

In production, use an exact image version instead of `latest` or `stable`.

**Read more:** [kubernetes_deployment_v1](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/deployment_v1) · [aws_s3_object](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_object) · [fileset](https://developer.hashicorp.com/terraform/language/functions/fileset)

## 10.6 Open it to the internet

**New idea: Ingress.** The rule that sends web traffic to a Service.

The Ingress carries instructions for the controller, called annotations:

```hcl
    annotations = merge(
      {
        "alb.ingress.kubernetes.io/scheme"      = "internet-facing"
        "alb.ingress.kubernetes.io/target-type" = "ip"
      },
      local.https_annotations,
    )
```

| Annotation | Meaning |
|---|---|
| `internet-facing` | The public can reach it |
| `target-type = ip` | The load balancer sends requests straight to the pods |

These two lines at the end of the Ingress matter when you destroy:

```hcl
  wait_for_load_balancer = true

  # On destroy, the controller must outlive the Ingress so it can delete the load balancer.
  depends_on = [helm_release.lbc]
```

Without `depends_on`, the load balancer could stay in your account, still costing money.

**Deploy it**

```bash
cd capstone/platform        # from the top of the repository
terraform init -backend-config=envs/dev.backend.hcl
terraform apply -var-file=envs/dev.tfvars      # 15 to add
terraform output store_url
```

Open the URL, and you should see **Hello from EKS**. The product list stays empty until you add the order service in module 11. A new load balancer can take a few minutes before its name works everywhere.

```bash
kubectl get pods,service,ingress -n store
```

**Release a new version.** Change a sentence in `site/index.html`, apply again, and watch the pods change:

```bash
terraform apply -var-file=envs/dev.tfvars
kubectl rollout status deployment/store -n store
```

**If a pod doesn't start**

```bash
kubectl get pods -n store
kubectl describe pod POD_NAME -n store
kubectl logs POD_NAME -n store -c fetch-site      # the init container
kubectl logs -n kube-system deployment/aws-load-balancer-controller
```

**If you are stopping here,** destroy `platform` first, then `infra`:

```bash
terraform destroy -var-file=envs/dev.tfvars
cd ../infra
terraform destroy -var-file=envs/dev.tfvars
```

**Read more:** [kubernetes_ingress_v1](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/ingress_v1) · [Ingress annotations](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/guide/ingress/annotations/)

---

[← Module 9](09-eks.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 11 →](11-database-secrets-images.md)

module "lbc_identity" {
  source = "../modules/pod-identity"

  cluster_name    = local.infra.cluster_name
  name            = "tfcourse-${var.environment}-lbc"
  namespace       = "kube-system"
  service_account = "aws-load-balancer-controller"

  # From the controller's own repository, release v3.8.0.
  policy_json = file("${path.module}/lbc_iam_policy.json")
}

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

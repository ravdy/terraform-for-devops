locals {
  api_enabled = var.api_image_tag != null
  api_labels  = { app = "store-api" }
}

# ---- Permission to read one secret and to send orders to one queue

data "aws_iam_policy_document" "api" {
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [local.infra.database.secret_arn]
  }

  statement {
    actions   = ["sqs:SendMessage"]
    resources = [local.infra.orders.queue.arn]
  }
}

module "api_identity" {
  source = "../modules/pod-identity"
  count  = local.api_enabled ? 1 : 0

  cluster_name    = local.infra.cluster_name
  name            = "tfcourse-${var.environment}-api"
  namespace       = "store"
  service_account = "store-api"
  policy_json     = data.aws_iam_policy_document.api.json
}

# ---- Kubernetes objects

resource "kubernetes_service_account_v1" "api" {
  count = local.api_enabled ? 1 : 0

  metadata {
    name      = module.api_identity[0].service_account
    namespace = kubernetes_namespace_v1.store.metadata[0].name
  }
}

resource "kubernetes_deployment_v1" "api" {
  count = local.api_enabled ? 1 : 0

  metadata {
    name      = "store-api"
    namespace = kubernetes_namespace_v1.store.metadata[0].name
    labels    = local.api_labels
  }

  spec {
    replicas = var.app_replicas

    selector {
      match_labels = local.api_labels
    }

    template {
      metadata {
        labels = local.api_labels
      }

      spec {
        service_account_name = kubernetes_service_account_v1.api[0].metadata[0].name

        container {
          name  = "api"
          image = "${local.infra.api_repository_url}:${var.api_image_tag}"

          port {
            container_port = 8080
          }

          # The secret's address, never the secret itself.
          dynamic "env" {
            for_each = {
              AWS_REGION    = var.region
              DB_HOST       = local.infra.database.host
              DB_PORT       = tostring(local.infra.database.port)
              DB_NAME       = local.infra.database.name
              DB_USER       = local.infra.database.username
              DB_SECRET_ARN = local.infra.database.secret_arn

              ORDERS_QUEUE_URL = local.infra.orders.queue.url
            }

            content {
              name  = env.key
              value = env.value
            }
          }

          resources {
            requests = {
              cpu    = "50m"
              memory = "128Mi"
            }
            limits = {
              memory = "256Mi"
            }
          }

          readiness_probe {
            http_get {
              path = "/api/healthz"
              port = 8080
            }
          }
        }
      }
    }
  }
}

resource "kubernetes_service_v1" "api" {
  count = local.api_enabled ? 1 : 0

  metadata {
    name      = "store-api"
    namespace = kubernetes_namespace_v1.store.metadata[0].name
    annotations = {
      "alb.ingress.kubernetes.io/healthcheck-path" = "/api/healthz"
    }
  }

  spec {
    selector = local.api_labels

    port {
      port        = 80
      target_port = 8080
    }
  }

  depends_on = [helm_release.lbc]
}

locals {
  app_labels = { app = "store" }
  site_files = fileset("${path.module}/site", "**")

  # Changes whenever any page changes, which makes Kubernetes roll the pods.
  site_hash = sha256(join("", [for f in local.site_files : filesha256("${path.module}/site/${f}")]))
}

# ---- Web pages in S3

resource "aws_s3_object" "site" {
  for_each = local.site_files

  bucket       = local.infra.site_bucket.name
  key          = "site/${each.value}"
  source       = "${path.module}/site/${each.value}"
  source_hash  = filesha256("${path.module}/site/${each.value}")
  content_type = "text/html"
}

# ---- Permission for the app's pods to read them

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

# ---- Kubernetes objects

resource "kubernetes_namespace_v1" "store" {
  metadata {
    name = "store"
  }
}

resource "kubernetes_service_account_v1" "store" {
  metadata {
    name      = module.store_identity.service_account
    namespace = kubernetes_namespace_v1.store.metadata[0].name
  }
}

resource "kubernetes_deployment_v1" "store" {
  metadata {
    name      = "store"
    namespace = kubernetes_namespace_v1.store.metadata[0].name
    labels    = local.app_labels
  }

  spec {
    replicas = var.app_replicas

    selector {
      match_labels = local.app_labels
    }

    template {
      metadata {
        labels      = local.app_labels
        annotations = { "tfcourse/site-hash" = local.site_hash }
      }

      spec {
        service_account_name = kubernetes_service_account_v1.store.metadata[0].name

        # Runs first: copies the pages from S3 into a shared folder.
        init_container {
          name  = "fetch-site"
          image = "public.ecr.aws/aws-cli/aws-cli:latest"
          args  = ["s3", "sync", "s3://${local.infra.site_bucket.name}/site", "/site"]

          volume_mount {
            name       = "site"
            mount_path = "/site"
          }
        }

        container {
          name  = "nginx"
          image = "public.ecr.aws/nginx/nginx:stable"

          port {
            container_port = 80
          }

          resources {
            requests = {
              cpu    = "50m"
              memory = "64Mi"
            }
            limits = {
              memory = "128Mi"
            }
          }

          readiness_probe {
            http_get {
              path = "/"
              port = 80
            }
          }

          volume_mount {
            name       = "site"
            mount_path = "/usr/share/nginx/html"
            read_only  = true
          }
        }

        volume {
          name = "site"
          empty_dir {}
        }
      }
    }
  }

  depends_on = [aws_s3_object.site]
}

resource "kubernetes_service_v1" "store" {
  metadata {
    name      = "store"
    namespace = kubernetes_namespace_v1.store.metadata[0].name
  }

  spec {
    selector = local.app_labels

    port {
      port        = 80
      target_port = 80
    }
  }

  # The controller checks new Services, so it must be running first.
  depends_on = [helm_release.lbc]
}

resource "kubernetes_ingress_v1" "store" {
  metadata {
    name      = "store"
    namespace = kubernetes_namespace_v1.store.metadata[0].name
    annotations = merge(
      {
        "alb.ingress.kubernetes.io/scheme"      = "internet-facing"
        "alb.ingress.kubernetes.io/target-type" = "ip"
      },
      local.https_annotations,
    )
  }

  spec {
    ingress_class_name = "alb"

    rule {
      http {
        dynamic "path" {
          for_each = kubernetes_service_v1.api

          content {
            path      = "/api"
            path_type = "Prefix"

            backend {
              service {
                name = path.value.metadata[0].name

                port {
                  number = 80
                }
              }
            }
          }
        }

        path {
          path      = "/"
          path_type = "Prefix"

          backend {
            service {
              name = kubernetes_service_v1.store.metadata[0].name

              port {
                number = 80
              }
            }
          }
        }
      }
    }
  }

  # Done only when the load balancer has an address.
  wait_for_load_balancer = true

  timeouts {
    create = "15m"
  }

  # On destroy, the controller must outlive the Ingress so it can delete the load balancer.
  depends_on = [helm_release.lbc]
}

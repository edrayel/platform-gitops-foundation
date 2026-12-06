locals {
  labels = merge(var.labels, {
    "app.kubernetes.io/name" = var.service_account_name
  })
}

resource "kubernetes_namespace_v1" "platform" {
  metadata {
    name   = var.namespace
    labels = local.labels
  }
}

resource "kubernetes_service_account_v1" "platform" {
  metadata {
    name      = var.service_account_name
    namespace = kubernetes_namespace_v1.platform.metadata[0].name
    labels    = local.labels
    annotations = {
      "vcluster-prep.poc/purpose" = "platform-workload-identity"
    }
  }
}

# Least-privilege example: allow reading configmaps in own namespace (demo only).
resource "kubernetes_role_v1" "platform_reader" {
  metadata {
    name      = "${var.service_account_name}-config-reader"
    namespace = kubernetes_namespace_v1.platform.metadata[0].name
    labels    = local.labels
  }

  rule {
    api_groups = [""]
    resources  = ["configmaps"]
    verbs      = ["get", "list", "watch"]
  }
}

resource "kubernetes_role_binding_v1" "platform_reader" {
  metadata {
    name      = "${var.service_account_name}-config-reader"
    namespace = kubernetes_namespace_v1.platform.metadata[0].name
    labels    = local.labels
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Role"
    name      = kubernetes_role_v1.platform_reader.metadata[0].name
  }

  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account_v1.platform.metadata[0].name
    namespace = kubernetes_namespace_v1.platform.metadata[0].name
  }
}

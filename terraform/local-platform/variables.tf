variable "kubeconfig_path" {
  description = "Path to kubeconfig used by the Kubernetes provider."
  type        = string
  default     = "~/.kube/config"
}

variable "kube_context" {
  description = "Kubernetes context to target (kind cluster for local PoC)."
  type        = string
  default     = "kind-vcp1"
}

variable "namespace" {
  description = "Namespace managed by this module."
  type        = string
  default     = "vcp1-platform"
}

variable "service_account_name" {
  description = "Service account for platform workloads."
  type        = string
  default     = "agent-platform"
}

variable "labels" {
  description = "Common labels applied to managed resources."
  type        = map(string)
  default = {
    "app.kubernetes.io/managed-by" = "terraform"
    "app.kubernetes.io/part-of"    = "vcluster-prep-poc1"
  }
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
}

variable "name" {
  description = "Start of the IAM role name"
  type        = string
}

variable "namespace" {
  description = "Kubernetes namespace of the service account"
  type        = string
}

variable "service_account" {
  description = "Kubernetes service account that receives the permissions"
  type        = string
}

variable "policy_json" {
  description = "IAM policy document, as JSON"
  type        = string
}

variable "name" {
  description = "Cluster name"
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes minor version, such as 1.36"
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets for the control plane interfaces and the nodes"
  type        = list(string)
}

variable "public_access_cidrs" {
  description = "Address ranges that can reach the Kubernetes API from the internet"
  type        = list(string)
}

variable "admin_principal_arns" {
  description = "IAM user or role ARNs that get full admin access to the cluster"
  type        = set(string)
}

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

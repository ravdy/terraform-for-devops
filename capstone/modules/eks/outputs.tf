output "cluster_name" {
  description = "Name of the EKS cluster"
  value       = aws_eks_cluster.this.name

  # Anyone who uses this output waits until the cluster can run pods.
  depends_on = [
    aws_eks_node_group.default,
    aws_eks_addon.coredns,
    aws_eks_access_policy_association.admin,
  ]
}

output "cluster_security_group_id" {
  description = "Security group shared by the nodes and their pods"
  value       = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}

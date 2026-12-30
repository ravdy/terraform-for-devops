output "service_account" {
  description = "Service account name, available once the permissions are in place"
  value       = aws_eks_pod_identity_association.this.service_account
}

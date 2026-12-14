output "AWS_ROLE_ARN" {
  description = "GitHub repository variable: role CI assumes with OIDC to push to ECR"
  value       = aws_iam_role.github_actions.arn
}

output "TERRAFORM_ROLE_ARN" {
  description = "GitHub repository variable: role the Terraform workflow assumes with OIDC"
  value       = aws_iam_role.terraform.arn
}

output "ECR_REPOSITORY_URL" {
  description = "Where CI pushes the app image"
  value       = aws_ecr_repository.app.repository_url
}

output "kubeconfig_command" {
  description = "Connect kubectl to the cluster"
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${aws_eks_cluster.this.name}"
}

output "argocd_url" {
  description = "ArgoCD dashboard"
  value       = "https://${var.dns_zone_name}"
}

output "load_balancer_hostname" {
  description = "NLB the ArgoCD hostname points to"
  value       = local.gateway_hostname
}

output "vault_url" {
  description = "Vault UI"
  value       = "https://${var.vault_dns_name}"
}

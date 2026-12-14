variable "region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "Name used for the cluster, VPC and other resources"
  type        = string
  default     = "gitops-pipeline"
}

variable "vpc_cidr" {
  description = "CIDR block of the VPC"
  type        = string
  default     = "10.30.0.0/16"
}

variable "kubernetes_version" {
  description = "EKS Kubernetes version"
  type        = string
  default     = "1.37"
}

variable "instance_type" {
  description = "Worker node instance type"
  type        = string
  default     = "t3.medium"
}

variable "node_count" {
  description = "Number of worker nodes"
  type        = number
  default     = 2
}

variable "ecr_repository" {
  description = "ECR repository the app image is pushed to"
  type        = string
  default     = "backend-app"
}

variable "github_repository" {
  description = "Repository (owner/name) whose CI may push images to ECR"
  type        = string
  default     = "PreciousDipe/Gitops-pipeline"
}

variable "github_owner_id" {
  description = "Numeric ID of the repository owner, used in GitHub's immutable-ID OIDC subject"
  type        = number
  default     = 45766007
}

variable "github_repository_id" {
  description = "Numeric ID of github_repository, used in GitHub's immutable-ID OIDC subject"
  type        = number
  default     = 1495499447
}

variable "parent_zone_name" {
  description = "Existing public Route 53 hosted zone of the root domain"
  type        = string
  default     = "preciousdipe.name.ng"
}

variable "dns_zone_name" {
  description = "Hostname ArgoCD is served on, created inside parent_zone_name"
  type        = string
  default     = "argocd.preciousdipe.name.ng"
}

variable "acme_email" {
  description = "Email registered with Let's Encrypt (export TF_VAR_acme_email)"
  type        = string
  validation {
    condition     = can(regex("^[^@ ]+@[^@ ]+[.][^@ ]+$", var.acme_email))
    error_message = "Set a valid email: export TF_VAR_acme_email=you@example.com"
  }
}

variable "aws_load_balancer_controller_version" {
  description = "AWS Load Balancer Controller version, used for both its IAM policy and its Helm chart"
  type        = string
  default     = "v3.5.0"
}

variable "cert_manager_version" {
  description = "cert-manager Helm chart version"
  type        = string
  default     = "v1.21.2"
}

variable "nginx_gateway_fabric_version" {
  description = "NGINX Gateway Fabric Helm chart version"
  type        = string
  default     = "2.7.2"
}

variable "gateway_api_version" {
  description = "Gateway API CRD release (must match what NGINX Gateway Fabric supports)"
  type        = string
  default     = "v1.6.1"
}

variable "gateway_name" {
  description = "Name of the Gateway in front of ArgoCD"
  type        = string
  default     = "gateway"
}

variable "gateway_namespace" {
  description = "Namespace of the Gateway"
  type        = string
  default     = "gateway"
}

variable "github_oauth_client_id" {
  description = "Client ID of the GitHub OAuth App used for ArgoCD sign-in (export TF_VAR_github_oauth_client_id)"
  type        = string
  validation {
    condition     = length(var.github_oauth_client_id) > 0
    error_message = "Set the GitHub OAuth App client ID: export TF_VAR_github_oauth_client_id=<client id>"
  }
}

variable "github_oauth_client_secret" {
  description = "Client secret of the GitHub OAuth App used for ArgoCD sign-in"
  type        = string
  sensitive   = true
  validation {
    condition     = length(var.github_oauth_client_secret) > 0
    error_message = "Set the GitHub OAuth App client secret (ARGOCD_GITHUB_CLIENT_SECRET)."
  }
}

variable "notification_email" {
  description = "Address ArgoCD emails when a sync succeeds or fails, or an app becomes Degraded"
  type        = string
  validation {
    condition     = can(regex("^[^@ ]+@[^@ ]+[.][^@ ]+$", var.notification_email))
    error_message = "Set a valid NOTIFICATION_EMAIL."
  }
}

variable "vault_dns_name" {
  description = "Hostname the Vault UI is served on, created inside parent_zone_name"
  type        = string
  default     = "vault.preciousdipe.name.ng"
}

variable "vault_root_token" {
  description = "Root token of the dev-mode Vault (it is reachable from the internet, so never use the default 'root')"
  type        = string
  sensitive   = true
  validation {
    condition     = length(var.vault_root_token) >= 20
    error_message = "VAULT_ROOT_TOKEN must be at least 20 characters, e.g. openssl rand -hex 24"
  }
}

variable "smtp_username" {
  description = "SMTP login ArgoCD sends notification emails with"
  type        = string
  sensitive   = true
}

variable "smtp_password" {
  description = "SMTP password (Gmail app password) ArgoCD sends notification emails with"
  type        = string
  sensitive   = true
}

variable "argocd_webhook_secret" {
  description = "Shared secret of the GitHub webhook that tells ArgoCD about new commits"
  type        = string
  sensitive   = true
  validation {
    condition     = length(var.argocd_webhook_secret) >= 20
    error_message = "ARGOCD_WEBHOOK_SECRET must be at least 20 characters, e.g. openssl rand -hex 24"
  }
}

variable "github_app_id" {
  description = "App ID of the GitHub App ArgoCD and Image Updater use to read and push to the repo"
  type        = string
  validation {
    condition     = can(regex("^[0-9]+$", var.github_app_id))
    error_message = "ARGOCD_GITHUB_APP_ID must be the numeric App ID, not the Client ID (Iv...)."
  }
}

variable "github_app_installation_id" {
  description = "Installation ID of that GitHub App on the repo"
  type        = string
  validation {
    condition     = can(regex("^[0-9]+$", var.github_app_installation_id))
    error_message = "ARGOCD_GITHUB_APP_INSTALLATION_ID must be the number at the end of the app's /installations/ URL."
  }
}

variable "github_app_private_key" {
  description = "Private key (PEM) of that GitHub App"
  type        = string
  sensitive   = true
}

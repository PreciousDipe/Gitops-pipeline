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
}

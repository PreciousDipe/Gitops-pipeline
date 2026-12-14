#!/usr/bin/env bash

set -euo pipefail

: "${ACME_EMAIL:?Set ACME_EMAIL (GitHub variable, or export it locally)}"
: "${NOTIFICATION_EMAIL:?Set NOTIFICATION_EMAIL (GitHub variable, or export it locally)}"
: "${ARGOCD_GITHUB_CLIENT_ID:?Set ARGOCD_GITHUB_CLIENT_ID (GitHub variable, or export it locally)}"
: "${ARGOCD_GITHUB_CLIENT_SECRET:?Set ARGOCD_GITHUB_CLIENT_SECRET (GitHub secret, or export it locally)}"
: "${ARGOCD_SMTP_USERNAME:?Set ARGOCD_SMTP_USERNAME (GitHub variable, or export it locally)}"
: "${ARGOCD_SMTP_PASSWORD:?Set ARGOCD_SMTP_PASSWORD (GitHub secret, or export it locally)}"
: "${VAULT_ROOT_TOKEN:?Set VAULT_ROOT_TOKEN (GitHub secret, or export it locally)}"
: "${ARGOCD_WEBHOOK_SECRET:?Set ARGOCD_WEBHOOK_SECRET (GitHub secret, or export it locally)}"
: "${ARGOCD_GITHUB_APP_ID:?Set ARGOCD_GITHUB_APP_ID (GitHub variable, or export it locally)}"
: "${ARGOCD_GITHUB_APP_INSTALLATION_ID:?Set ARGOCD_GITHUB_APP_INSTALLATION_ID (GitHub variable, or export it locally)}"
: "${ARGOCD_GITHUB_APP_PRIVATE_KEY:?Set ARGOCD_GITHUB_APP_PRIVATE_KEY (GitHub secret, or export it locally)}"

cd "$(dirname "$0")/../infrastructure"

cat > terraform.tfvars <<EOF
# ── General ───────────────────────────────────────────────────────────────────
region = "us-east-1"
name   = "gitops-pipeline"

# ── Network and EKS ───────────────────────────────────────────────────────────
vpc_cidr           = "10.30.0.0/16"
kubernetes_version = "1.37"
instance_type      = "t3.medium"
node_count         = 2

# ── ECR and GitHub OIDC ───────────────────────────────────────────────────────
ecr_repository       = "backend-app"
github_repository    = "PreciousDipe/Gitops-pipeline"
github_owner_id      = 45766007
github_repository_id = 1495499447

# ── DNS and TLS for ArgoCD and Vault ──────────────────────────────────────────
parent_zone_name = "preciousdipe.name.ng"
dns_zone_name    = "argocd.preciousdipe.name.ng"
vault_dns_name   = "vault.preciousdipe.name.ng"
acme_email       = "${ACME_EMAIL}"

# ── ArgoCD email notifications ────────────────────────────────────────────────
notification_email = "${NOTIFICATION_EMAIL}"
smtp_username      = "${ARGOCD_SMTP_USERNAME}"
smtp_password      = "${ARGOCD_SMTP_PASSWORD}"

# ── ArgoCD sign-in with GitHub ────────────────────────────────────────────────
github_oauth_client_id     = "${ARGOCD_GITHUB_CLIENT_ID}"
github_oauth_client_secret = "${ARGOCD_GITHUB_CLIENT_SECRET}"

# ── ArgoCD repo access (GitHub App) ───────────────────────────────────────────
github_app_id              = "${ARGOCD_GITHUB_APP_ID}"
github_app_installation_id = "${ARGOCD_GITHUB_APP_INSTALLATION_ID}"
github_app_private_key     = <<KEY
${ARGOCD_GITHUB_APP_PRIVATE_KEY}
KEY

# ── ArgoCD GitHub webhook ─────────────────────────────────────────────────────
argocd_webhook_secret = "${ARGOCD_WEBHOOK_SECRET}"

# ── Vault ─────────────────────────────────────────────────────────────────────
vault_root_token = "${VAULT_ROOT_TOKEN}"

# ── Cluster add-on versions ───────────────────────────────────────────────────
aws_load_balancer_controller_version = "v3.5.0"
cert_manager_version                 = "v1.21.2"
nginx_gateway_fabric_version         = "2.7.2"
gateway_api_version                  = "v1.6.1"
EOF

chmod 600 terraform.tfvars

echo "Generated infrastructure/terraform.tfvars (secrets hidden):"
awk '/^github_app_private_key/ { print "github_app_private_key     = \"***\""; skip = 1; next }
     skip && /^KEY$/ { skip = 0; next }
     !skip' terraform.tfvars |
  sed -E 's/^((github_oauth_client_secret|argocd_webhook_secret|smtp_username|smtp_password|vault_root_token) *= *).*/\1"***"/'

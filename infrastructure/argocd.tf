locals {
  argocd_config = "${path.module}/../config/argocd"
  argocd_cm     = { for k, v in yamldecode(file("${local.argocd_config}/argocd-cm.yaml")).data : k => replace(v, "GITHUB_CLIENT_ID", var.github_oauth_client_id) }
  argocd_rbac   = yamldecode(file("${local.argocd_config}/argocd-rbac-cm.yaml")).data
  argocd_params = yamldecode(file("${local.argocd_config}/argocd-cmd-params-cm.yaml")).data
  notifications = yamldecode(file("${local.argocd_config}/argocd-notifications-cm.yaml")).data
  ecr_registry  = split("/", aws_ecr_repository.app.repository_url)[0]

  vault_setup = <<-EOT
    export VAULT_TOKEN="$VAULT_DEV_ROOT_TOKEN_ID"
    until vault status >/dev/null 2>&1; do sleep 2; done
    vault auth enable kubernetes || true
    vault write auth/kubernetes/config kubernetes_host="https://$KUBERNETES_PORT_443_TCP_ADDR:443"
    echo 'path "secret/data/argocd/*" { capabilities = ["read"] }' | vault policy write argocd -
    vault write auth/kubernetes/role/argocd bound_service_account_names=vault-reader bound_service_account_namespaces=argocd policies=argocd ttl=1h
  EOT
}

resource "helm_release" "argocd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  namespace        = "argocd"
  create_namespace = true
  wait             = true
  timeout          = 600

  values = [yamlencode({
    global = { domain = var.dns_zone_name }
    configs = {
      cm     = local.argocd_cm
      rbac   = local.argocd_rbac
      params = local.argocd_params
      secret = {
        githubSecret = var.argocd_webhook_secret
        extra        = { "dex.github.clientSecret" = var.github_oauth_client_secret }
      }
    }
    notifications = {
      notifiers     = { for k, v in local.notifications : k => v if startswith(k, "service.") }
      templates     = { for k, v in local.notifications : k => v if startswith(k, "template.") }
      triggers      = { for k, v in local.notifications : k => v if startswith(k, "trigger.") }
      subscriptions = yamldecode(replace(local.notifications["subscriptions"], "NOTIFICATION_EMAIL", var.notification_email))
      secret = {
        items = {
          email-username = var.smtp_username
          email-password = var.smtp_password
        }
      }
    }
  })]

  depends_on = [aws_eks_node_group.default]
}

resource "helm_release" "argocd_image_updater" {
  name       = "argocd-image-updater"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-image-updater"
  namespace  = "argocd"
  wait       = true

  values = [yamlencode({
    serviceAccount = { create = true, name = "argocd-image-updater-controller" }
    config = {
      registries = [{
        name        = "ECR"
        prefix      = local.ecr_registry
        api_url     = "https://${local.ecr_registry}"
        credentials = "ext:/scripts/ecr-login.sh"
        credsexpire = "10h"
      }]
    }
    authScripts = {
      enabled = true
      scripts = {
        "ecr-login.sh" = "#!/bin/sh\necho \"AWS:$(aws ecr get-login-password --region ${var.region})\"\n"
      }
    }
  })]

  depends_on = [helm_release.argocd, aws_eks_pod_identity_association.image_updater]
}

resource "helm_release" "vault" {
  name             = "vault"
  repository       = "https://helm.releases.hashicorp.com"
  chart            = "vault"
  namespace        = "vault"
  create_namespace = true
  wait             = true

  values = [yamlencode({
    injector = { enabled = false }
    server = {
      dev       = { enabled = true, devRootToken = var.vault_root_token }
      postStart = ["/bin/sh", "-c", local.vault_setup]
    }
  })]

  depends_on = [aws_eks_node_group.default]
}

resource "helm_release" "external_secrets" {
  name             = "external-secrets"
  repository       = "https://charts.external-secrets.io"
  chart            = "external-secrets"
  namespace        = "external-secrets"
  create_namespace = true
  wait             = true

  depends_on = [aws_eks_node_group.default]
}

locals {
  argocd_files = yamldecode(file("${local.argocd_config}/kustomization.yaml")).resources
  argocd_documents = flatten([
    for f in local.argocd_files : [
      for doc in split("\n---\n", replace(file("${local.argocd_config}/${f}"), "\r\n", "\n")) : doc
      if trimspace(doc) != ""
    ]
  ])
}

resource "kubectl_manifest" "argocd_config" {
  for_each = {
    for doc in local.argocd_documents :
    "${yamldecode(doc).kind}/${try(yamldecode(doc).metadata.namespace, "")}/${yamldecode(doc).metadata.name}" => doc
  }

  yaml_body         = each.value
  server_side_apply = true

  depends_on = [
    helm_release.argocd,
    helm_release.argocd_image_updater,
    helm_release.vault,
    helm_release.external_secrets,
    kubectl_manifest.gateway,
  ]
}

resource "kubernetes_secret_v1" "repo_github_app" {
  metadata {
    name      = "github-app-repo"
    namespace = "argocd"
    labels    = { "argocd.argoproj.io/secret-type" = "repository" }
  }

  data = {
    type                    = "git"
    url                     = "https://github.com/${var.github_repository}.git"
    githubAppID             = var.github_app_id
    githubAppInstallationID = var.github_app_installation_id
    githubAppPrivateKey     = var.github_app_private_key
  }

  depends_on = [helm_release.argocd]
}

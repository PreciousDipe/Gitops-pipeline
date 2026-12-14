data "http" "gateway_api_crds" {
  url = "https://github.com/kubernetes-sigs/gateway-api/releases/download/${var.gateway_api_version}/standard-install.yaml"

  lifecycle {
    postcondition {
      condition     = self.status_code == 200
      error_message = "Could not download Gateway API ${var.gateway_api_version} CRDs."
    }
  }
}

data "kubectl_file_documents" "gateway_api_crds" {
  content = data.http.gateway_api_crds.response_body
}

resource "kubectl_manifest" "gateway_api_crds" {
  for_each = data.kubectl_file_documents.gateway_api_crds.manifests

  yaml_body         = each.value
  server_side_apply = true
  force_conflicts   = true
}

resource "helm_release" "nginx_gateway_fabric" {
  name             = "ngf"
  repository       = "oci://ghcr.io/nginx/charts"
  chart            = "nginx-gateway-fabric"
  version          = var.nginx_gateway_fabric_version
  namespace        = "nginx-gateway"
  create_namespace = true
  wait             = true
  timeout          = 600

  depends_on = [kubectl_manifest.gateway_api_crds, helm_release.aws_load_balancer_controller]
}

resource "kubernetes_namespace_v1" "gateway" {
  metadata {
    name   = var.gateway_namespace
    labels = { "app.kubernetes.io/managed-by" = "terraform" }
  }
}

resource "kubectl_manifest" "gateway_proxy" {
  yaml_body = yamlencode({
    apiVersion = "gateway.nginx.org/v1alpha2"
    kind       = "NginxProxy"
    metadata   = { name = "${var.gateway_name}-proxy", namespace = kubernetes_namespace_v1.gateway.metadata[0].name }
    spec = {
      kubernetes = {
        service = {
          type                  = "LoadBalancer"
          loadBalancerClass     = "service.k8s.aws/nlb"
          externalTrafficPolicy = "Cluster"
          patches = [{
            type = "StrategicMerge"
            value = {
              metadata = {
                annotations = {
                  "service.beta.kubernetes.io/aws-load-balancer-scheme"          = "internet-facing"
                  "service.beta.kubernetes.io/aws-load-balancer-nlb-target-type" = "ip"
                }
              }
            }
          }]
        }
      }
    }
  })

  depends_on = [helm_release.nginx_gateway_fabric, helm_release.aws_load_balancer_controller]
}

resource "kubectl_manifest" "gateway_certificate" {
  yaml_body = yamlencode({
    apiVersion = "cert-manager.io/v1"
    kind       = "Certificate"
    metadata   = { name = "${var.gateway_name}-tls", namespace = kubernetes_namespace_v1.gateway.metadata[0].name }
    spec = {
      secretName = "${var.gateway_name}-tls"
      dnsNames   = [var.dns_zone_name, var.vault_dns_name]
      issuerRef  = { name = "letsencrypt", kind = "ClusterIssuer", group = "cert-manager.io" }
    }
  })

  depends_on = [kubectl_manifest.letsencrypt_issuer]
}

locals {
  gateway_listeners = [
    { name = "https", hostname = var.dns_zone_name, namespace = "argocd" },
    { name = "https-vault", hostname = var.vault_dns_name, namespace = "vault" },
  ]
}

resource "kubectl_manifest" "gateway" {
  yaml_body = yamlencode({
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "Gateway"
    metadata   = { name = var.gateway_name, namespace = kubernetes_namespace_v1.gateway.metadata[0].name }
    spec = {
      gatewayClassName = "nginx"
      infrastructure = {
        parametersRef = { group = "gateway.nginx.org", kind = "NginxProxy", name = "${var.gateway_name}-proxy" }
      }
      listeners = [for l in local.gateway_listeners : {
        name     = l.name
        protocol = "HTTPS"
        port     = 443
        hostname = l.hostname
        tls = {
          mode            = "Terminate"
          certificateRefs = [{ kind = "Secret", name = "${var.gateway_name}-tls" }]
        }
        allowedRoutes = {
          namespaces = {
            from     = "Selector"
            selector = { matchLabels = { "kubernetes.io/metadata.name" = l.namespace } }
          }
        }
      }]
    }
  })

  depends_on = [kubectl_manifest.gateway_proxy, kubectl_manifest.gateway_certificate]
}

data "kubernetes_service_v1" "gateway" {
  metadata {
    name      = "${var.gateway_name}-nginx"
    namespace = kubernetes_namespace_v1.gateway.metadata[0].name
  }

  depends_on = [kubectl_manifest.gateway]
}

locals {
  gateway_hostname = try(data.kubernetes_service_v1.gateway.status[0].load_balancer[0].ingress[0].hostname, "")
}

resource "aws_route53_record" "argocd" {
  zone_id         = data.aws_route53_zone.parent.zone_id
  name            = var.dns_zone_name
  type            = "CNAME"
  ttl             = 300
  records         = [local.gateway_hostname]
  allow_overwrite = true

  lifecycle {
    precondition {
      condition     = local.gateway_hostname != ""
      error_message = "The gateway load balancer has no hostname yet. Wait a minute and run terraform apply again."
    }
  }
}

resource "kubectl_manifest" "vault_route" {
  yaml_body = yamlencode({
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "HTTPRoute"
    metadata   = { name = "vault", namespace = "vault" }
    spec = {
      parentRefs = [{ name = var.gateway_name, namespace = var.gateway_namespace, sectionName = "https-vault" }]
      hostnames  = [var.vault_dns_name]
      rules      = [{ backendRefs = [{ name = "vault", port = 8200 }] }]
    }
  })

  depends_on = [kubectl_manifest.gateway, helm_release.vault]
}

resource "aws_route53_record" "vault" {
  zone_id         = data.aws_route53_zone.parent.zone_id
  name            = var.vault_dns_name
  type            = "CNAME"
  ttl             = 300
  records         = [local.gateway_hostname]
  allow_overwrite = true

  lifecycle {
    precondition {
      condition     = local.gateway_hostname != ""
      error_message = "The gateway load balancer has no hostname yet. Wait a minute and run terraform apply again."
    }
  }
}

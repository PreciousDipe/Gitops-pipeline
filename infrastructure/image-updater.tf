resource "aws_eks_addon" "pod_identity_agent" {
  cluster_name = aws_eks_cluster.this.name
  addon_name   = "eks-pod-identity-agent"

  depends_on = [aws_eks_node_group.default]
}

data "aws_iam_policy_document" "image_updater_assume" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "image_updater" {
  name               = "${var.name}-image-updater"
  assume_role_policy = data.aws_iam_policy_document.image_updater_assume.json
}

data "aws_iam_policy_document" "image_updater" {
  statement {
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    actions = [
      "ecr:BatchGetImage",
      "ecr:DescribeImages",
      "ecr:GetDownloadUrlForLayer",
      "ecr:ListImages",
    ]
    resources = [aws_ecr_repository.app.arn]
  }
}

resource "aws_iam_role_policy" "image_updater" {
  name   = "ecr-read"
  role   = aws_iam_role.image_updater.id
  policy = data.aws_iam_policy_document.image_updater.json
}

resource "aws_eks_pod_identity_association" "image_updater" {
  cluster_name    = aws_eks_cluster.this.name
  namespace       = "argocd"
  service_account = "argocd-image-updater-controller"
  role_arn        = aws_iam_role.image_updater.arn
}

data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "this" {
  name_prefix        = "${var.name}-"
  assume_role_policy = data.aws_iam_policy_document.assume.json
}

resource "aws_iam_policy" "this" {
  name_prefix = "${var.name}-"
  policy      = var.policy_json
}

resource "aws_iam_role_policy_attachment" "this" {
  role       = aws_iam_role.this.name
  policy_arn = aws_iam_policy.this.arn
}

resource "aws_eks_pod_identity_association" "this" {
  cluster_name    = var.cluster_name
  namespace       = var.namespace
  service_account = var.service_account
  role_arn        = aws_iam_role.this.arn

  depends_on = [aws_iam_role_policy_attachment.this]
}

# EKS needs a few seconds to pass the association on to the cluster. A pod that
# starts earlier gets no credentials, and doesn't get them later either. AWS has
# nothing we could ask, so this is a fixed wait.
resource "time_sleep" "association" {
  create_duration = "20s"

  triggers = {
    association_id = aws_eks_pod_identity_association.this.association_id
  }
}

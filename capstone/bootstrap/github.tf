# Lets GitHub Actions get short-lived AWS credentials, with no stored keys.

variable "github_subject_prefix" {
  description = <<-EOT
    Start of the OIDC subject for your repository. Leave null to skip CI set-up.
    Repositories created after 15 July 2026: repo:OWNER@OWNER_ID/REPO@REPO_ID
    Older repositories: repo:OWNER/REPO
  EOT
  type        = string
  default     = null

  validation {
    condition     = var.github_subject_prefix == null ? true : can(regex("^repo:[^*:]+/[^*:]+$", var.github_subject_prefix))
    error_message = "Use repo:OWNER@OWNER_ID/REPO@REPO_ID or repo:OWNER/REPO, with no wildcards."
  }
}

variable "github_provider_exists" {
  description = "Set to true if this AWS account already has a sign-in provider for GitHub. An account can have only one."
  type        = bool
  default     = false
}

locals {
  github_enabled = var.github_subject_prefix != null
  github_provider_arn = one(concat(
    aws_iam_openid_connect_provider.github[*].arn,
    data.aws_iam_openid_connect_provider.github[*].arn,
  ))

  github_roles = local.github_enabled ? {
    plan = {
      subject = "${var.github_subject_prefix}:pull_request"
      policy  = "arn:aws:iam::aws:policy/ReadOnlyAccess"
    }
    apply = {
      subject = "${var.github_subject_prefix}:environment:dev"
      policy  = "arn:aws:iam::aws:policy/AdministratorAccess" # training account only
    }
  } : {}
}

resource "aws_iam_openid_connect_provider" "github" {
  count = local.github_enabled && !var.github_provider_exists ? 1 : 0

  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

# Another project made it, so we only look it up.
data "aws_iam_openid_connect_provider" "github" {
  count = local.github_enabled && var.github_provider_exists ? 1 : 0

  url = "https://token.actions.githubusercontent.com"
}

data "aws_iam_policy_document" "github_assume" {
  for_each = local.github_roles

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.github_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [each.value.subject]
    }
  }
}

resource "aws_iam_role" "github" {
  for_each = local.github_roles

  name               = "tfcourse-github-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.github_assume[each.key].json
}

resource "aws_iam_role_policy_attachment" "github" {
  for_each = local.github_roles

  role       = aws_iam_role.github[each.key].name
  policy_arn = each.value.policy
}

# ReadOnlyAccess leaves out secret values. The database module reads its own
# password back during a plan, so the plan role may read that kind of secret only.
data "aws_iam_policy_document" "github_plan_secrets" {
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = ["arn:aws:secretsmanager:*:*:secret:tfcourse-*-db-*"]
  }
}

resource "aws_iam_role_policy" "github_plan_secrets" {
  count = local.github_enabled ? 1 : 0

  name   = "read-database-password"
  role   = aws_iam_role.github["plan"].id
  policy = data.aws_iam_policy_document.github_plan_secrets.json
}

output "github_role_arns" {
  description = "Save these as GitHub repository variables"
  value       = { for k, r in aws_iam_role.github : k => r.arn }
}

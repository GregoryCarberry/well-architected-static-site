terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

data "aws_caller_identity" "current" {}

# -----------------------------------------------------------------------------
# Inputs expected by this module (declared in variables.tf):
#   - var.project_name   : string
#   - var.repo_full_name : string   # e.g., "GregoryCarberry/well-architected-static-site"
#   - var.tags           : map(string)
# -----------------------------------------------------------------------------

# -----------------------------------------------------------------------------
# GitHub OIDC provider
# -----------------------------------------------------------------------------
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]

  # Current GitHub OIDC thumbprint (HashiCorp docs / AWS examples).
  # If GitHub rotates certs, you may need to add/rotate this value.
  thumbprint_list = [
    "6938fd4d98bab03faadb97b34396831e3780aea1"
  ]

  tags = var.tags
}

# -----------------------------------------------------------------------------
# Trust policy for GitHub Actions via OIDC
#  - Locks to the intended repository's main branch
#  - 'aud' must be sts.amazonaws.com
# -----------------------------------------------------------------------------
data "aws_iam_policy_document" "gh_oidc_trust" {
  statement {
    effect = "Allow"

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    actions = ["sts:AssumeRoleWithWebIdentity"]

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.repo_full_name}:ref:refs/heads/main"]
    }
  }
}

# -----------------------------------------------------------------------------
# Deploy role assumed by GitHub Actions
# -----------------------------------------------------------------------------
resource "aws_iam_role" "gh_actions_deploy" {
  name               = "wa-static-site-gh-deploy"
  description        = "GitHub Actions deploy role for ${var.project_name} via OIDC"
  assume_role_policy = data.aws_iam_policy_document.gh_oidc_trust.json
  tags               = var.tags
}

# -----------------------------------------------------------------------------
# Content deployment and read-only access to the existing Terraform state.
# -----------------------------------------------------------------------------
data "aws_iam_policy_document" "gh_deploy_policy" {
  statement {
    sid       = "ListSiteObjects"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [var.site_bucket_arn]
  }

  statement {
    sid       = "SyncSiteObjects"
    effect    = "Allow"
    actions   = ["s3:PutObject", "s3:DeleteObject", "s3:AbortMultipartUpload"]
    resources = ["${var.site_bucket_arn}/*"]
  }

  statement {
    sid    = "CloudFrontInvalidate"
    effect = "Allow"
    actions = [
      "cloudfront:CreateInvalidation"
    ]
    resources = [var.cloudfront_distribution_arn]
  }

  statement {
    sid       = "ListStateWorkspaces"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = ["arn:aws:s3:::wa-static-site-tfstate-412717960006"]
    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["env:/", "env:/*"]
    }
  }

  statement {
    sid       = "ReadStateOutputs"
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["arn:aws:s3:::wa-static-site-tfstate-412717960006/well-architected-static-site/terraform.tfstate"]
  }

  statement {
    sid       = "ReadStateChecksum"
    effect    = "Allow"
    actions   = ["dynamodb:GetItem"]
    resources = ["arn:aws:dynamodb:eu-west-1:${data.aws_caller_identity.current.account_id}:table/wa-static-site-tf-locks"]
  }
}

resource "aws_iam_policy" "gh_deploy_policy" {
  name   = "wa-static-site-gh-deploy-policy"
  policy = data.aws_iam_policy_document.gh_deploy_policy.json
}

resource "aws_iam_role_policy_attachment" "gh_deploy_attach" {
  role       = aws_iam_role.gh_actions_deploy.name
  policy_arn = aws_iam_policy.gh_deploy_policy.arn
}
# -----------------------------------------------------------------------------

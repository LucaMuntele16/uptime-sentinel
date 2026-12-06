data "aws_caller_identity" "current" {} #returns the AWS account id

locals {
  account_id = data.aws_caller_identity.current.account_id
  oidc_host  = "token.actions.githubusercontent.com" #adress from which github issues the token
}

resource "aws_iam_openid_connect_provider" "github" { #tell aws to trust tokens signed by github
  url            = "https://${local.oidc_host}"
  client_id_list = ["sts.amazonaws.com"] #tokens must be meant for AWS
}

#who may assume the plan role: only runs from pull requests of this repo
data "aws_iam_policy_document" "trust_pr" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"] #the call a workflow makes to swap its github token for aws credentials

    principals { #the caller is the github identity provider we registered above
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    #token must be meant for aws
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:aud"
      values   = ["sts.amazonaws.com"]
    }

    #token must come from a pull request of this exact repo
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:sub"
      values   = ["repo:${var.github_repo}:pull_request"]
    }
  }
}

# who may assume the deploy role: only runs on the main branch of this repo
data "aws_iam_policy_document" "trust_main" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    # token must be meant for aws
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:aud"
      values   = ["sts.amazonaws.com"]
    }

    # token must come from the main branch, so nothing unreviewed can deploy
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:sub"
      values   = ["repo:${var.github_repo}:ref:refs/heads/main"]
    }
  }
}

#role the pull request workflow assumes to run terraform plan
resource "aws_iam_role" "plan" {
  name               = "gha-${var.project}-plan"
  assume_role_policy = data.aws_iam_policy_document.trust_pr.json
}

# aws managed policy: read everything, change nothing
resource "aws_iam_role_policy_attachment" "plan_readonly" {
  role       = aws_iam_role.plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# what plan needs on the state bucket
data "aws_iam_policy_document" "state_access" {
  # list the objects in the bucket (applies to the bucket itself)
  statement {
    actions   = ["s3:ListBucket"]
    resources = ["arn:aws:s3:::${var.state_bucket}"]
  }

  # read the state, write and remove the temporary lock file (applies to objects inside)
  statement {
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["arn:aws:s3:::${var.state_bucket}/*"]
  }
}

# inline policy: lives inside the role, not shared
resource "aws_iam_role_policy" "plan_state" {
  name   = "terraform-state"
  role   = aws_iam_role.plan.id
  policy = data.aws_iam_policy_document.state_access.json
}

# role the main-branch workflow assumes to apply changes
resource "aws_iam_role" "deploy" {
  name               = "gha-${var.project}-deploy"
  assume_role_policy = data.aws_iam_policy_document.trust_main.json
}

# aws managed policy: every service except iam and organizations
resource "aws_iam_role_policy_attachment" "deploy_poweruser" {
  role       = aws_iam_role.deploy.name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

# iam rights for the deploy role, limited to the project's own roles
data "aws_iam_policy_document" "deploy_iam" {
  statement {
    actions = [
      "iam:CreateRole", "iam:DeleteRole", "iam:GetRole", "iam:PassRole",
      "iam:TagRole", "iam:UntagRole", "iam:UpdateAssumeRolePolicy",
      "iam:PutRolePolicy", "iam:DeleteRolePolicy", "iam:GetRolePolicy",
      "iam:ListRolePolicies", "iam:ListAttachedRolePolicies",
      "iam:AttachRolePolicy", "iam:DetachRolePolicy",
    ]

    # only roles named uptime-sentinel-*, so the gha-* roles stay out of reach
    resources = ["arn:aws:iam::${local.account_id}:role/${var.project}-*"]
  }
}

resource "aws_iam_role_policy" "deploy_iam" {
  name   = "iam-for-project-roles"
  role   = aws_iam_role.deploy.id
  policy = data.aws_iam_policy_document.deploy_iam.json
}
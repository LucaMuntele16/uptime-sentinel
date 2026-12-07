data "aws_caller_identity" "current" {} #returns the AWS account id

locals {
  account_id = data.aws_caller_identity.current.account_id
  oidc_host  = "token.actions.githubusercontent.com" #adress from which github issues the token
}

# ===== PROVIDER: aws trusts tokens signed by github =====
resource "aws_iam_openid_connect_provider" "github" { #tell aws to trust tokens signed by github
  url            = "https://${local.oidc_host}"
  client_id_list = ["sts.amazonaws.com"] #tokens must be meant for AWS
}

# ===== TRUST: who may wear the plan role (pull requests) =====
data "aws_iam_policy_document" "trust_plan_doc" {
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

# ===== TRUST: who may wear the deploy role (main branch) =====
data "aws_iam_policy_document" "trust_deploy_doc" {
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

# ===== ROLE: plan (badge worn by pull request runs) =====
resource "aws_iam_role" "plan" {
  name               = "gha-${var.project}-plan"
  assume_role_policy = data.aws_iam_policy_document.trust_plan_doc.json
}

# ===== PERM (aws made, attached): plan can read everything =====
resource "aws_iam_role_policy_attachment" "perm_plan_aws_readonly" {
  role       = aws_iam_role.plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# ===== PERM (our own, inline): plan can use the state bucket =====
data "aws_iam_policy_document" "perm_plan_state_doc" {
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
resource "aws_iam_role_policy" "perm_plan_state" {
  name   = "terraform-state"
  role   = aws_iam_role.plan.id
  policy = data.aws_iam_policy_document.perm_plan_state_doc.json
}

# ===== ROLE: deploy (badge worn by main branch runs) =====
# role the main-branch workflow assumes to apply changes
resource "aws_iam_role" "deploy" {
  name               = "gha-${var.project}-deploy"
  assume_role_policy = data.aws_iam_policy_document.trust_deploy_doc.json
}

# ===== PERM (aws made, attached): deploy can manage most services =====
# aws managed policy: every service except iam and organizations
resource "aws_iam_role_policy_attachment" "perm_deploy_aws_poweruser" {
  role       = aws_iam_role.deploy.name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

# ===== PERM (our own, inline): deploy can manage only the project roles =====
# iam rights for the deploy role, limited to the project's own roles
data "aws_iam_policy_document" "perm_deploy_iam_roles_doc" {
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

resource "aws_iam_role_policy" "perm_deploy_iam_roles" {
  name   = "iam-for-project-roles"
  role   = aws_iam_role.deploy.id
  policy = data.aws_iam_policy_document.perm_deploy_iam_roles_doc.json
}

# ===== renamed resources: same objects, new names (no destroy) =====
moved {
  from = aws_iam_role_policy_attachment.plan_readonly
  to   = aws_iam_role_policy_attachment.perm_plan_aws_readonly
}

moved {
  from = aws_iam_role_policy.plan_state
  to   = aws_iam_role_policy.perm_plan_state
}

moved {
  from = aws_iam_role_policy_attachment.deploy_poweruser
  to   = aws_iam_role_policy_attachment.perm_deploy_aws_poweruser
}

moved {
  from = aws_iam_role_policy.deploy_iam
  to   = aws_iam_role_policy.perm_deploy_iam_roles
}
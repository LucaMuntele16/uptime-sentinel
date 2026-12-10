# role "deploy": worn by runs on the main branch, can change infrastructure
# order: 1 trust (who) -> 2 role -> 3 perm aws attached -> 4 perm inline

# ===== 1. TRUST: who may wear the deploy role (main branch) =====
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

# ===== 2. ROLE: deploy (badge worn by main branch runs) =====
# role the main-branch workflow assumes to apply changes
resource "aws_iam_role" "deploy" {
  name               = "gha-${var.project}-deploy"
  assume_role_policy = data.aws_iam_policy_document.trust_deploy_doc.json
}

# ===== 3. PERM (aws made, attached): deploy can manage most services =====
# aws managed policy: every service except iam and organizations
resource "aws_iam_role_policy_attachment" "perm_deploy_aws_poweruser" {
  role       = aws_iam_role.deploy.name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

# ===== 4. PERM (our own, inline): deploy can manage only the project roles =====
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
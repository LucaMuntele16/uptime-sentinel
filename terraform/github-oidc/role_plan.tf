# role "plan": worn by pull request runs, can only read
# order: 1 trust (who) -> 2 role -> 3 perm aws attached -> 4 perm inline

# ===== 1. TRUST: who may wear the plan role (pull requests) =====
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

# ===== 2. ROLE: plan (badge worn by pull request runs) =====
resource "aws_iam_role" "plan" {
  name               = "gha-${var.project}-plan"
  assume_role_policy = data.aws_iam_policy_document.trust_plan_doc.json
}

# ===== 3. PERM (aws made, attached): plan can read everything =====
resource "aws_iam_role_policy_attachment" "perm_plan_aws_readonly" {
  role       = aws_iam_role.plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# ===== 4. PERM (our own, inline): plan can use the state bucket =====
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
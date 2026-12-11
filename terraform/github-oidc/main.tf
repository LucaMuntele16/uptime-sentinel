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
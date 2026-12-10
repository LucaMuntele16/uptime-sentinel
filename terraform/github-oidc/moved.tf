# renamed resources: same objects, new names (no destroy)
# safe to delete once every state has been applied with the new names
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
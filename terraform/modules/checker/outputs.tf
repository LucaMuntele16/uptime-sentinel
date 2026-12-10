output "role_arn" { # the Lambda function resource will need the full ARN of the role.
  value = aws_iam_role.lambda.arn
}

output "role_name" {
  value = aws_iam_role.lambda.name
}

output "log_group_name" { # handy when reading logs with the AWS CLI.
  value = aws_cloudwatch_log_group.lambda.name
}

output "function_name" { #name of the deployed function
  value = aws_lambda_function.checker.function_name
}

output "schedule_expression" {
  value = aws_cloudwatch_event_rule.schedule.schedule_expression
}

output "function_arn" {
  value = aws_lambda_function.checker.arn
}

resource "aws_cloudwatch_event_rule" "schedule" { # the clock: triggers on a schedule (every 5 minutes by default)
  name                = "${var.function_name}-schedule"
  description         = "Triggers the websites checks"
  schedule_expression = var.schedule_expression
  state               = var.schedule_enabled ? "ENABLED" : "DISABLED" # allows pausing the schedule without deleting anything
  tags                = var.tags
}

resource "aws_cloudwatch_event_target" "checker" { # what the clock triggers: our lambda function
  rule = aws_cloudwatch_event_rule.schedule.name
  arn  = aws_lambda_function.checker.arn
}

resource "aws_lambda_permission" "allow_eventbridge" { # lets eventbridge invoke the function (without this: access denied, no runs)
  statement_id  = "AllowEventBridgeInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.checker.function_name
  # who is allowed: the eventbridge service
  principal = "events.amazonaws.com"
  # only this specific rule, not any rule in the account
  source_arn = aws_cloudwatch_event_rule.schedule.arn
}
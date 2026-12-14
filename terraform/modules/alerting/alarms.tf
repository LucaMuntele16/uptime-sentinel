# alarm 1: the lambda ran but failed
resource "aws_cloudwatch_metric_alarm" "errors" {
  alarm_name        = "${var.name}-lambda-errors"
  alarm_description = "checker lambda failed, read the logs in /aws/lambda/${var.function_name}"

  namespace   = "AWS/Lambda"
  metric_name = "Errors"
  dimensions  = { FunctionName = var.function_name }

  statistic           = "Sum"
  period              = 300 # look at 5-minute windows
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"

  # no data = the lambda did not run = no errors, so this is fine
  treat_missing_data = "notBreaching"

  alarm_actions = [aws_sns_topic.alerts.arn] # when it goes into alarm
  ok_actions    = [aws_sns_topic.alerts.arn] # when it recovers

  tags = var.tags
}

# alarm 2: the lambda did not run at all
resource "aws_cloudwatch_metric_alarm" "no_invocations" {
  alarm_name        = "${var.name}-lambda-not-running"
  alarm_description = "checker lambda was not invoked in the last 15 minutes, check the eventbridge schedule"

  namespace   = "AWS/Lambda"
  metric_name = "Invocations"
  dimensions  = { FunctionName = var.function_name }

  statistic           = "Sum"
  period              = 900 # 15 minutes, the schedule runs every 5
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "LessThanThreshold"

  # no data = no invocations, and that is exactly what we want to catch
  treat_missing_data = "breaching"

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  tags = var.tags
}
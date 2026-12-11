data "aws_iam_policy_document" "assume_lambda" { # trust policy: only the Lambda service may assume this role.
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda" { # the role itself. it cannot do anything until we attach permissions.
  name               = "${var.function_name}-role"
  assume_role_policy = data.aws_iam_policy_document.assume_lambda.json
  tags               = var.tags
}

resource "aws_cloudwatch_log_group" "lambda" {           # create the log group ourselves so we control retention
  name              = "/aws/lambda/${var.function_name}" # (otherwise Lambda creates one that keeps logs forever).
  retention_in_days = var.log_retention_days
  tags              = var.tags
}

data "aws_iam_policy_document" "lambda_permmissions" { # permissions: least privilege, so only what the function really needs.
  statement {
    sid       = "WriteResults" # write results to one specific table
    actions   = ["dynamodb:PutItem"]
    resources = [var.table_arn]
  }

  statement { # write logs to our own log group only. the ":*" covers its log streams.
    sid       = "WriteLogs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.lambda.arn}:*"]
  }
}

resource "aws_iam_role_policy" "lambda" { # attach the permissions directly to the role
  name   = "${var.function_name}-policy"
  role   = aws_iam_role.lambda.id
  policy = data.aws_iam_policy_document.lambda_permmissions.json
}

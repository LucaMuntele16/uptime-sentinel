resource "aws_lambda_function" "checker" { # the lambda function that runs the website checks
    function_name = var.function_name
    role = aws_iam_role.lambda.arn
    package_type = "Image" #runs from an Docker Image, not from a zip
    image_uri = var.image_uri
    architectures = ["x86_64"]
    timeout = var.timeout_s
    memory_size = var.memory_mb

    environment {
      variables = { # env vars read by handler.py
        DYNAMODB_TABLE = var.table_name # table name for the storage code
        STORE_RESULTS = "true"
        THRESHOLD_MS = tostring(var.threshold_ms) # env vars are strings, so convert the number
      }
    }

    logging_config {  # send logs to the log group we created
      log_format = "Text"
      log_group = aws_cloudwatch_log_group.lambda.name   
    }
    # make sure permissions exist before the function starts
    depends_on = [aws_iam_role_policy.lambda]

    tags = var.tags
}

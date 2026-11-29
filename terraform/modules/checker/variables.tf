variable "function_name" { # used to name the role and the log group, so all names stay in sync.
    type = string
    description = "Lambda function name (used for role and log group)"
}

variable "table_arn" { # the role will be allowed to write only to this one table.
    type = string
    description = "DynamoDB table ARN where we write the results"
}

variable "log_retention_days" { # logs cost money, so we do not keep them forever.
    type = number
    description = "Number of days we retain the logs"
    default = 14
}

variable "tags" {
    type = map(string)
    default = {}
}
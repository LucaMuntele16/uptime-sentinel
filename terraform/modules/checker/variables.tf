variable "function_name" { # used to name the role and the log group, so all names stay in sync.
  type        = string
  description = "Lambda function name (used for role and log group)"
}

variable "table_arn" { # the role will be allowed to write only to this one table.
  type        = string
  description = "DynamoDB table ARN where we write the results"
}

variable "log_retention_days" { # logs cost money, so we do not keep them forever.
  type        = number
  description = "Number of days we retain the logs"
  default     = 14
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "image_uri" {
  type        = string
  description = "ECR image with tag (repo:tag)"
}

variable "table_name" {
  type        = string
  description = "DynamoDB table name"
}

variable "timeout_s" {
  type    = number
  default = 30
}

variable "memory_mb" {
  type    = number
  default = 256
}

variable "threshold_ms" {
  type        = number
  description = "Threshold for which a site is declared DEGRADED"
  default     = 1500
}

variable "schedule_expression" {
  type    = string
  default = "rate(5 minutes)"
}

variable "schedule_enabled" {
  type    = bool
  default = false
}
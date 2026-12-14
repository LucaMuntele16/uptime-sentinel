variable "name" {
  type        = string
  description = "prefix for alerting resources, e.g. uptime-sentinel-dev"
}

variable "function_name" {
  type        = string
  description = "name of the lambda function to monitor"
}

# sensitive: terraform hides it in plan and apply output
variable "alert_email" {
  type        = string
  sensitive   = true
  description = "email that receives alarm notifications"
}

variable "tags" {
  type    = map(string)
  default = {}
}
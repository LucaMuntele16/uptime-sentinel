variable "image_tag" {
  type        = string
  description = "ECR image tag (commit SHA)"
}

variable "alert_email" {
  type        = string
  sensitive   = true
  description = "email that receives alarm notifications"
}
variable "github_repo" {
  description = "LucaMuntele16/uptime-sentinel"
  type        = string
}

variable "state_bucket" {
  description = "Name of the Terraform state bucket"
  type        = string
}

variable "project" {
  type    = string
  default = "uptime-sentinel"
}
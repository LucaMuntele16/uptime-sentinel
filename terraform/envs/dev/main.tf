terraform {
  required_version = ">=1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~>6.0"
    }
  }
}

provider "aws" {
  region = "eu-central-1"
}

output "environment" {
  value = "dev"
}

locals {
  project = "uptime-sentinel"
  env     = "dev"

  tags = {
    Project     = local.project
    Environment = local.env
    ManagedBy   = "terraform"
  }
}

module "storage" {
  source     = "../../modules/storage"
  table_name = "${local.project}-${local.env}-results"
  tags       = local.tags
}

module "registry" {
  source          = "../../modules/registry"
  repository_name = "${local.project}-${local.env}-checker"
  tags            = local.tags
}

module "checker" {                        # reuse the checker module; the table ARN comes from the storage module
  source        = "../../modules/checker" # so terraform creates the table first and the policy after it
  function_name = "${local.project}-${local.env}-checker"
  table_arn     = module.storage.table_arn
  tags          = local.tags
  image_uri     = "${module.registry.repository_url}:${var.image_tag}"
  table_name    = module.storage.table_name
}

# alarms + sns topic that watch the checker lambda
module "alerting" {
  source        = "../../modules/alerting"
  name          = "${local.project}-${local.env}"
  function_name = module.checker.function_name
  alert_email   = var.alert_email
  tags          = local.tags
}

output "role_arn" {
  value = module.checker.role_arn # re-export the role ARN so we can see it after "terraform apply".
}

output "table_name" {
  value = module.storage.table_name
}

output "repository_url" {
  value = module.registry.repository_url
}

output "function_name" {
  value = module.checker.function_name
}
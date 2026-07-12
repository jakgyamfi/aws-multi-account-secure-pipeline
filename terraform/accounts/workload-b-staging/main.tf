terraform {
  required_version = ">= 1.10"

  backend "s3" {} # bucket/key/region injected at `terraform init`

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

module "baseline" {
  source      = "../../modules/baseline"
  environment = var.environment
}

module "network" {
  source      = "../../modules/vpc"
  project     = module.baseline.project # constant, defined once in baseline
  environment = var.environment
  vpc_cidr    = var.vpc_cidr
  tags        = module.baseline.tags
}

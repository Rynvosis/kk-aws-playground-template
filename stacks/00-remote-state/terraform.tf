terraform {
  required_version = ">= 1.10.0"
  required_providers {
    aws    = { source = "hashicorp/aws",    version = "~> 5.0" }
    random = { source = "hashicorp/random", version = "~> 3.0" }
    local  = { source = "hashicorp/local",  version = "~> 2.0" }
  }
}

provider "aws" {
  region              = var.region
  allowed_account_ids = [var.playground_account_id]
}
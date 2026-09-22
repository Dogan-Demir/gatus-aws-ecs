terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5"
    }
  }
}

# Configure the AWS Provider
provider "aws" {
  region = "eu-west-2"
}
provider "cloudflare" {
  api_token = var.cloudflare_api_token
}
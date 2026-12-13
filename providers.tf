terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.74.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "2.9.1"
    }
  }
}

provider "aws" {
  region                   = "us-east-1"
  shared_credentials_files = ["/home/mrt/.aws/credentials"]
  profile                  = "vscode"
  default_tags {
    tags = {
      App = "mtc-app"
    }
  }
}
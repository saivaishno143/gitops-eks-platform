terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.60" }
  }

  # bucket is created by terraform/bootstrap; pass it at init time:
  #   terraform init -backend-config="bucket=<your-state-bucket>"
  backend "s3" {
    key            = "gitops-eks-platform/prod/terraform.tfstate"
    region         = "ap-south-1"
    dynamodb_table = "terraform-state-lock"
    encrypt        = true
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Project     = "gitops-eks-platform"
      Environment = "prod"
      ManagedBy   = "terraform"
    }
  }
}

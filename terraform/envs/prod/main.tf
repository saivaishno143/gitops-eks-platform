locals {
  name         = "gitops-${var.environment}"
  cluster_name = "gitops-${var.environment}-eks"
}

module "vpc" {
  source             = "../../modules/vpc"
  name               = local.name
  cidr               = var.vpc_cidr
  az_count           = var.az_count
  single_nat_gateway = var.single_nat_gateway
  cluster_name       = local.cluster_name
}

module "eks" {
  source             = "../../modules/eks"
  cluster_name       = local.cluster_name
  cluster_version    = var.cluster_version
  vpc_id             = module.vpc.vpc_id
  private_subnet_ids = module.vpc.private_subnet_ids

  node_instance_types = var.node_instance_types
  node_capacity_type  = var.node_capacity_type
  node_min_size       = var.node_min_size
  node_max_size       = var.node_max_size
  node_desired_size   = var.node_desired_size
}

module "ecr" {
  source       = "../../modules/ecr"
  repositories = ["sample-app"]
  force_delete = var.environment != "prod"
}

module "github_oidc" {
  source               = "../../modules/github-oidc"
  github_repository    = var.github_repository
  role_name            = "github-actions-ecr-push-prod"
  ecr_repository_arns  = module.ecr.repository_arns
  create_oidc_provider = var.create_github_oidc_provider
}

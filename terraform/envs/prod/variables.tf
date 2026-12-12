variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "environment" { type = string }
variable "vpc_cidr" { type = string }

variable "az_count" {
  type    = number
  default = 3
}

variable "single_nat_gateway" {
  type    = bool
  default = false
}

variable "cluster_version" {
  type    = string
  default = "1.30"
}

variable "node_instance_types" { type = list(string) }
variable "node_capacity_type" { type = string }
variable "node_min_size" { type = number }
variable "node_max_size" { type = number }
variable "node_desired_size" { type = number }

variable "github_repository" {
  type    = string
  default = "saivaishno143/gitops-eks-platform"
}

variable "create_github_oidc_provider" {
  type        = bool
  default     = true
  description = "Set false in the second env applied to the same AWS account"
}

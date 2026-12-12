variable "github_repository" {
  type        = string
  description = "owner/repo allowed to assume the role"
}

variable "role_name" {
  type    = string
  default = "github-actions-ecr-push"
}

variable "ecr_repository_arns" { type = list(string) }

variable "create_oidc_provider" {
  type        = bool
  default     = true
  description = "Only one GitHub OIDC provider can exist per AWS account"
}

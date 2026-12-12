variable "name" {
  type = string
}

variable "cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "az_count" {
  type    = number
  default = 3
  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "Use 2 or 3 AZs for a highly available cluster."
  }
}

variable "single_nat_gateway" {
  type        = bool
  default     = false
  description = "true = one shared NAT (cheaper, dev); false = one NAT per AZ (HA, prod)"
}

variable "cluster_name" {
  type        = string
  description = "EKS cluster name, used for subnet discovery tags"
}

variable "tags" {
  type    = map(string)
  default = {}
}

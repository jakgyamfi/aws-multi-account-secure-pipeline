variable "environment" {
  description = "Environment name. Matches the account dir and the GitHub environment."
  type        = string
  default     = "workload-b-staging"
}

variable "vpc_cidr" {
  description = "This account's /16. All subnets are derived from it."
  type        = string
  default     = "10.21.0.0/16"
}

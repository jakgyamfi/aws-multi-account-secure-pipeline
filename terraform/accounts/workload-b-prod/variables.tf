variable "environment" {
  description = "Environment name. Matches the account dir and the GitHub environment."
  type        = string
  default     = "workload-b-prod"
}

variable "vpc_cidr" {
  description = "This account's /16. All subnets are derived from it."
  type        = string
  default     = "10.11.0.0/16"
}

variable "environment" {
  description = "Environment name. Matches the account dir and the GitHub environment."
  type        = string
  default     = "workload-a-prod"
}

variable "vpc_cidr" {
  description = "This account's /16. All subnets are derived from it."
  type        = string
  default     = "10.10.0.0/16"
}

variable "tenant_bucket_name" {
  description = "Globally-unique tenant asset bucket for this account."
  type        = string
  default     = "example-workload-a-prod-assets"
}

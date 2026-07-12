variable "project" {
  type = string
}

variable "environment" {
  type = string
}

variable "vpc_cidr" {
  description = "The account's /16. All subnets are derived from this."
  type        = string
}

variable "az_count" {
  description = "How many AZs to spread across. 2 is the sensible minimum."
  type        = number
  default     = 2
}

variable "tags" {
  type = map(string)
}

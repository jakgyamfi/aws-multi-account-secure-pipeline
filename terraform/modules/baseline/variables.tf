# project and owner are identical across accounts, so their defaults live here
# -- defined ONCE. Each account passes only its own environment.
variable "project" {
  type    = string
  default = "example"
}

variable "owner" {
  type    = string
  default = "platform-team"
}

# environment differs per account, so no default -- each account passes its own.
variable "environment" {
  type = string
}

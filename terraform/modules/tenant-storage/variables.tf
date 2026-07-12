# This module needs only these two. It does NOT take project/environment --
# the tags (built by baseline) already carry Project + Environment.
variable "bucket_name" {
  type = string
}

variable "tags" {
  type = map(string)
}

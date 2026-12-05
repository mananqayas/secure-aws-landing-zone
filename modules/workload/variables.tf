variable "vpc_id" {
  type        = string
  description = "VPC Id"
}
variable "is_prod" {
  type        = bool
  description = "Prod flag"
  default     = false
}

variable "public_subnet_ids" {
  type        = list(string)
  description = "Public subnet ids"
  default     = []
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "Private subnet ids"
}
variable "kms_key_arn" {
  type        = string
  description = "KMS key arn"
}
variable "boundary_policy" {
  type        = string
  description = "Permissions boundary policy"
}
variable "s3_prefix_list" {
  type        = string
  description = "S3 prefix id"
}

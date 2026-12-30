variable "vpc_id" {
  type        = string
  description = "VPC Id"
}
variable "is_prod" {
  type        = bool
  description = "Prod flag"
  default     = false
}

variable "env_name" {
  type        = string
  description = "Environment name"
  default     = "dev"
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

variable "deletion_protection" {
  type        = bool
  description = "RDS deletion protection flag"
  default     = false
}

variable "skip_final_snapshot" {
  type        = bool
  description = "RDS final snapshot flag"
  default     = true
}

variable "final_snapshot_identifier" {
  type        = string
  description = "RDS final snapshot identifier name"
  default     = null
}
variable "backup_retention_period" {
  type        = number
  description = "RDS automated backup period"
  default     = 0
}
variable "aws_backup_plan_lifecycle_period" {
  type        = number
  description = "Backup retention period for AWS Backup"
  default     = 7
}

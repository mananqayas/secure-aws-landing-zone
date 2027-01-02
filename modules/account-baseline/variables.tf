variable "management_account_id" {
  type        = string
  description = "Management account id"
}
variable "enable_config_aggregator" {
  type        = bool
  description = "Config aggregator iam:PassRole flag"
  default     = false
}

variable "is_audit_account" {
  type        = bool
  description = "Flag for audit account SLR statement grants"
  default     = false
}
variable "enable_elb_slr" {
  type        = bool
  description = "Grant terraform-deploy creation of the Elastic Load Balancing service-linked role, for accounts that run load balancers"
  default     = false
}

variable "enable_workload_instance_profile_role" {
  type        = bool
  description = "Grant terraform-deploy to be able to manage EC2 instance profile roles lifecycle"
  default     = false
}

variable "enable_backup_iam_pass_role" {
  type        = bool
  description = "Grant terraform-deploy to be able to pass role to AWS Backup plan selection"
  default     = false
}

variable "enable_ec2_iam_pass_role" {
  type        = bool
  description = "Grant terraform-deploy to pass role to EC2 instances"
  default     = false
}


variable "enable_backup_slr" {
  type        = bool
  description = "Grant terraform-deploy to create and read SLR for AWS Backup"
  default     = false
}

variable "enable_backup_restore_slr" {
  type        = bool
  description = "Grant terraform-deploy to create and read SLR for AWS Backup Restore Testing"
  default     = false
}

variable "enable_rds_slr" {
  type        = bool
  description = "Grant terraform-deploy to create and read SLR for AWS RDS"
  default     = false
}

variable "enable_eice_slr" {
  type        = bool
  description = "Grant terraform-deploy to create and read SLR for EC2 Instance Connect Endpoint"
  default     = false
}

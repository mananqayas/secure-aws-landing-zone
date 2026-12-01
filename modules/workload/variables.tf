variable "vpc_id" {
  type        = string
  description = "VPC Id"
}
variable "is_prod" {
  type        = bool
  description = "Prod flag"
  default     = false
}

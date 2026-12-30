# module "workload" {
#   env_name                         = "prod"
#   source                           = "../../modules/workload/"
#   vpc_id                           = module.vpc.vpc_id
#   public_subnet_ids                = module.vpc.public_subnet_ids
#   private_subnet_ids               = module.vpc.private_subnet_ids
#   kms_key_arn                      = module.kms.key_arn
#   boundary_policy                  = module.baseline.boundary_policy
#   s3_prefix_list                   = module.vpc.s3_prefix_list
#   deletion_protection              = false
#   skip_final_snapshot              = true
#   # final_snapshot_identifier        = "prod-db-snapshot-on-delete"
#   aws_backup_plan_lifecycle_period = 35
# 
# }

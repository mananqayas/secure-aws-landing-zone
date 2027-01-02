# module "workload" {
# 
#   source             = "../../modules/workload/"
#   vpc_id             = module.vpc.vpc_id
#   env_name           = "dev"
#   public_subnet_ids  = module.vpc.public_subnet_ids
#   private_subnet_ids = module.vpc.private_subnet_ids
#   kms_key_arn        = module.kms.key_arn
#   boundary_policy    = module.baseline.boundary_policy
#   s3_prefix_list     = module.vpc.s3_prefix_list
# }

module "workload" {

  source             = "../../modules/workload/"
  vpc_id             = module.vpc.vpc_id
  public_subnet_ids  = module.vpc.public_subnet_ids
  private_subnet_ids = module.vpc.private_subnet_ids
  kms_key_arn        = module.kms.key_arn
  boundary_policy = module.account_baseline.boundary_policy
}

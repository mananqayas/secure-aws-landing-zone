module "workload" {

  source = "../../modules/workload/"
  vpc_id = module.vpc.vpc_id
}

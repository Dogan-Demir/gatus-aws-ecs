module "vpc" {
  source                     = "./modules/vpc"
  vpc_cidr                   = var.vpc_cidr
  subnet_a_cidr              = var.subnet_a_cidr
  subnet_b_cidr              = var.subnet_b_cidr
  subnet_a_availability_zone = var.subnet_a_availability_zone
  subnet_b_availability_zone = var.subnet_b_availability_zone
}

module "security_groups" {
  source = "./modules/security_groups"
  vpc_id = module.vpc.vpc_id
}
module "ecr" {
  source    = "./modules/ecr"
  repo_name = var.repo_name
}
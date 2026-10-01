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
module "ecs" {
  source             = "./modules/ecs"
  subnet_a           = module.vpc.subnet_a_id
  subnet_b           = module.vpc.subnet_b_id
  ecs_sg             = module.security_groups.ecs_sg_id
  ecr_repo           = module.ecr.repo_uri
  memory_amount      = var.memory_amount
  cpu_amount         = var.cpu_amount
  service_name       = var.service_name
  image_tag          = var.image_tag
  container_port     = var.container_port
  desired_task_count = var.desired_task_count
  cluster_name       = var.cluster_name
  target_group_arn   = module.gatus-alb.target_group_arn
}
module "gatus-alb" {
  source          = "./modules/alb"
  alb_sg_id       = module.security_groups.alb_sg_id
  subnets_id      = [module.vpc.subnet_a_id, module.vpc.subnet_b_id]
  vpc_id          = module.vpc.vpc_id
  certificate_arn = module.certificate_gatus.certificate_arn
}
module "certificate_gatus" {
  source          = "./modules/acm"
  domain_name     = var.domain_name
  route53_zone_id = data.aws_route53_zone.main.zone_id
}



data "aws_route53_zone" "main" {
  name = "dogandevops.uk"
}


resource "aws_route53_record" "route53_record" {
  name    = "gatus.dogandevops.uk"
  zone_id = data.aws_route53_zone.main.zone_id
  type    = "A"
  alias {
    name                   = module.gatus-alb.alb_dns_name
    zone_id                = module.gatus-alb.alb_zone_id
    evaluate_target_health = true
  }
}
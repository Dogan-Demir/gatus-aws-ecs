data "terraform_remote_state" "bootstrap" {
  backend = "s3"
  config = {
    bucket = "dogan-gatus-terraform-state"
    key    = "bootstrap/terraform.tfstate"
    region = "eu-west-2"
  }
}


module "vpc" {
  source   = "../modules/vpc"
  vpc_cidr = var.vpc_cidr
  azs      = var.azs
}

module "security_groups" {
  source = "../modules/security_groups"
  vpc_id = module.vpc.vpc_id
}

module "ecs" {
  source             = "../modules/ecs"
  subnet_ids         = module.vpc.private_subnet_ids
  ecs_sg             = module.security_groups.ecs_sg_id
  ecr_repo           = data.terraform_remote_state.bootstrap.outputs.ecr_url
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
  source          = "../modules/alb"
  alb_sg_id       = module.security_groups.alb_sg_id
  subnets_id      = module.vpc.public_subnet_ids
  vpc_id          = module.vpc.vpc_id
  certificate_arn = data.terraform_remote_state.bootstrap.outputs.certificate_arn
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
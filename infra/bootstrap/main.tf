module "ecr" {
  source    = "../modules/ecr"
  repo_name = var.repo_name
}
module "acm" {
  source          = "../modules/acm"
  domain_name     = var.domain_name
  route53_zone_id = data.aws_route53_zone.main.zone_id
}

data "aws_route53_zone" "main" {
  name = "dogandevops.uk"
}
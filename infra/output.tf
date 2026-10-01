output "vpc_id" {
  description = "ID of the VPC"
  value       = module.vpc.vpc_id
}
output "subnet_a_id" {
  description = "ID of subnet A"
  value       = module.vpc.subnet_a_id
}
output "subnet_b_id" {
  description = "ID of subnet b"
  value       = module.vpc.subnet_b_id
}
output "route53_nameservers" {
  value = data.aws_route53_zone.main.name_servers
}
output "ecs_execution_role_arn" {
  value = module.ecs.execution_role_arn
}
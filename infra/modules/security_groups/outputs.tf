output "alb_sg_id" {
  value = aws_security_group.gatus-alb-sg.id
}
output "ecs_sg_id" {
  value = aws_security_group.gatus-ecs-sg.id
}
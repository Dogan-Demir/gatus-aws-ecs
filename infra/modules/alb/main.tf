resource "aws_alb" "gatus_alb" {
  name               = "gatus-alb"
  load_balancer_type = "application"
  security_groups    = [var.alb_sg_id]
  subnets            = var.subnets_id
}
resource "aws_alb_target_group" "gatus_alb_target_group" {
  name        = "gatus-alb-target-group"
  port        = 8080
  protocol    = "HTTP"
  target_type = "ip"
  vpc_id      = var.vpc_id
  health_check {
    path = "/health"
  }
}
resource "aws_alb_listener" "https_listener" {
  certificate_arn   = var.certificate_arn
  load_balancer_arn = aws_alb.gatus_alb.arn
  port              = 443
  protocol          = "HTTPS"
  default_action {
    type             = "forward"
    target_group_arn = aws_alb_target_group.gatus_alb_target_group.arn
  }
}
resource "aws_alb_listener" "http_listener" {
  load_balancer_arn = aws_alb.gatus_alb.arn
  port              = 80
  protocol          = "HTTP"
  default_action {
    type = "redirect"
    redirect {
      status_code = "HTTP_301"
      port        = 443
      protocol    = "HTTPS"
    }
  }
}
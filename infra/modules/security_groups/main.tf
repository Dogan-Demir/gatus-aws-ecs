resource "aws_security_group" "gatus-alb-sg" {
  #   inbound 80 all
  #   inbounr 443 all
  #   outbound all
  vpc_id = var.vpc_id

}
resource "aws_security_group" "gatus-ecs-sg" {
  #   inbound 8080 from alb sg
  #   outbound all
  vpc_id = var.vpc_id

}

resource "aws_vpc_security_group_ingress_rule" "allow_80" {
  security_group_id = aws_security_group.gatus-alb-sg.id

  from_port   = 80
  ip_protocol = "tcp"
  to_port     = 80
  cidr_ipv4   = "0.0.0.0/0"
}
resource "aws_vpc_security_group_ingress_rule" "allow_443" {
  security_group_id = aws_security_group.gatus-alb-sg.id

  from_port   = 443
  ip_protocol = "tcp"
  to_port     = 443
  cidr_ipv4   = "0.0.0.0/0"
}
resource "aws_vpc_security_group_egress_rule" "allow_all_out_alb" {
  security_group_id = aws_security_group.gatus-alb-sg.id
  ip_protocol       = -1
  cidr_ipv4         = "0.0.0.0/0"
}
resource "aws_vpc_security_group_ingress_rule" "allow_from_alb" {
  security_group_id = aws_security_group.gatus-ecs-sg.id

  from_port                    = 8080
  to_port                      = 8080
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.gatus-alb-sg.id
}
resource "aws_vpc_security_group_egress_rule" "allow_all_out_ecs" {
  security_group_id = aws_security_group.gatus-ecs-sg.id
  ip_protocol       = -1
  cidr_ipv4         = "0.0.0.0/0"
}
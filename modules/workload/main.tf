data "aws_caller_identity" "current" {}

resource "aws_security_group" "alb_sg" {
  name        = "workload-${var.is_prod ? "prod" : "dev"}-alb-sg"
  description = "Allow HTTP from public internet to ALB"
  vpc_id      = var.vpc_id
  tags = {
    Name = "workload-${var.is_prod ? "prod" : "dev"}-alb-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "inbound_from_all_80" {

  security_group_id = aws_security_group.alb_sg.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "outbound_to_instance_8080" {

  security_group_id            = aws_security_group.alb_sg.id
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
  referenced_security_group_id = aws_security_group.instance_sg.id

}
resource "aws_security_group" "instance_sg" {

  name        = "workload-${var.is_prod ? "prod" : "dev"}-instance-sg"
  description = "Allow HTTP on port TCP Port 8080"
  vpc_id      = var.vpc_id
  tags = {
    Name = "workload-${var.is_prod ? "prod" : "dev"}-instance-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "inbound_from_alb_8080" {
  security_group_id            = aws_security_group.instance_sg.id
  referenced_security_group_id = aws_security_group.alb_sg.id
  from_port                    = 8080
  to_port                      = 8080
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "outbound_to_rds_5432" {
  security_group_id            = aws_security_group.instance_sg.id
  referenced_security_group_id = aws_security_group.rds_sg.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}


resource "aws_vpc_security_group_egress_rule" "outbound_to_s3_prefix_list" {
  security_group_id = aws_security_group.instance_sg.id
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  prefix_list_id    = var.s3_prefix_list
}

resource "aws_vpc_security_group_egress_rule" "outbound_to_secrets_interface_gw_sg" {
  security_group_id            = aws_security_group.instance_sg.id
  from_port                    = 443
  to_port                      = 443
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.secretssg.id
}

resource "aws_security_group" "rds_sg" {
  name        = "workload-${var.is_prod ? "prod" : "dev"}-rds-sg"
  description = "Allow incoming from instance on port 5432"
  vpc_id      = var.vpc_id
  tags = {
    Name = "workload-${var.is_prod ? "prod" : "dev"}-rds-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "inbound_from_instance_5432" {
  security_group_id            = aws_security_group.rds_sg.id
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.instance_sg.id
  ip_protocol                  = "tcp"

}

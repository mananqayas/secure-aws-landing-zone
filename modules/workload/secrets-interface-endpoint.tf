resource "aws_security_group" "secretssg" {
  name        = "workload-${var.is_prod ? "prod" : "dev"}-secrets-ep-sg"
  description = "Secrets manager interface endpoint SG"
  vpc_id      = var.vpc_id
  tags = {
    Name = "workload-${var.is_prod ? "prod" : "dev"}-secrets-ep-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "ingress_from_ec2" {
  security_group_id = aws_security_group.secretssg.id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443

  referenced_security_group_id = aws_security_group.instance_sg.id
}

data "aws_vpc_endpoint_service" "secretsmanager" {

  service      = "secretsmanager"
  service_type = "Interface"
}

resource "aws_vpc_endpoint" "secrets" {
  vpc_id              = var.vpc_id
  service_name        = data.aws_vpc_endpoint_service.secretsmanager.service_name
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [var.private_subnet_ids[0]]
  security_group_ids  = [aws_security_group.secretssg.id]
  private_dns_enabled = true
}

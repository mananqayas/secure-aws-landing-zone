resource "aws_security_group" "eice_sg" {
  name        = "workload-${var.is_prod ? "prod" : "dev"}-eice-sg"
  description = "Allow EICE outbound to 22 port of private instance"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_egress_rule" "outbound_to_instance_22" {
  security_group_id            = aws_security_group.eice_sg.id
  from_port                    = 22
  to_port                      = 22
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.instance_sg.id
}

resource "aws_vpc_security_group_ingress_rule" "inbound_from_eice_sg_22" {
  security_group_id            = aws_security_group.instance_sg.id
  from_port                    = 22
  to_port                      = 22
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.eice_sg.id
}

# resource "aws_ec2_instance_connect_endpoint" "eice_endpoint" {
#   subnet_id          = var.private_subnet_ids[0]
#   security_group_ids = [aws_security_group.eice_sg.id]
#   preserve_client_ip = false
# }

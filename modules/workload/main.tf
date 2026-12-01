data "aws_caller_identity" "current" {}

resource "aws_security_group" "alb_sg" {
  name        = "allow_public_http"
  description = "Allow HTTP from public internet to ALB"
  vpc_id      = var.vpc_id
  tags = {
    Name = "allow_http_alb"
  }
}

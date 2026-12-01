resource "aws_lb" "workload_lb" {
  name               = "workload-${var.is_prod ? "prod" : "dev"}-lb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb_sg.id]
  subnets            = var.public_subnet_ids

  tags = {
    Name = "workload-${var.is_prod ? "prod" : "dev"}-lb"
  }
}

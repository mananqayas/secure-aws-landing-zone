resource "aws_lb" "workload_lb" {
  depends_on         = [aws_instance.private_instance]
  name               = "workload-${var.is_prod ? "prod" : "dev"}-lb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb_sg.id]
  subnets            = var.public_subnet_ids

  tags = {
    Name = "workload-${var.is_prod ? "prod" : "dev"}-lb"
  }
}

resource "aws_lb_listener" "workload_lb_listener" {
  load_balancer_arn = aws_lb.workload_lb.arn
  port              = "80"
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.backend.arn
  }
}

resource "aws_lb_target_group" "backend" {
  name     = "backend-tg"
  port     = 8080
  protocol = "HTTP"
  vpc_id   = var.vpc_id
  health_check {
    enabled             = true
    interval            = 30
    matcher             = 200
    protocol            = "HTTP"
    path                = "/health"
    port                = "traffic-port"
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}

resource "aws_lb_target_group_attachment" "instance" {
  target_group_arn = aws_lb_target_group.backend.arn
  target_id        = aws_instance.private_instance.id
}


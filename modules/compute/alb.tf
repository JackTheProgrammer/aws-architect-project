resource "aws_security_group" "alb" {
  name        = "rahbar-c8-alb-sg"
  description = "Allows inbound HTTP 80 from internet to Rahbar ALB"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "HTTP from Internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.tags, { Name = "rahbar-c8-alb-sg" })
}

resource "aws_lb" "app" {
  name               = "rahbar-app-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = slice(data.aws_subnets.default.ids, 0, min(3, length(data.aws_subnets.default.ids)))

  tags = merge(var.tags, { Name = "rahbar-app-alb" })
}

# Target Group 1: Stable v1 Production Fleet (90% traffic weight)
resource "aws_lb_target_group" "v1_stable" {
  name     = "rahbar-tg-v1-stable"
  port     = 8080
  protocol = "HTTP"
  vpc_id   = data.aws_vpc.default.id

  health_check {
    path                = "/health"
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 15
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }

  tags = merge(var.tags, { Name = "rahbar-tg-v1-stable", Release = "v1" })
}

# Target Group 2: Canary v2 Release Fleet (10% traffic weight)
resource "aws_lb_target_group" "v2_canary" {
  name     = "rahbar-tg-v2-canary"
  port     = 8080
  protocol = "HTTP"
  vpc_id   = data.aws_vpc.default.id

  health_check {
    path                = "/health"
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 15
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }

  tags = merge(var.tags, { Name = "rahbar-tg-v2-canary", Release = "v2-canary" })
}

# HTTP Listener with Weighted Forward Action (90% v1 / 10% v2)
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "forward"

    forward {
      target_group {
        arn    = aws_lb_target_group.v1_stable.arn
        weight = 90
      }

      target_group {
        arn    = aws_lb_target_group.v2_canary.arn
        weight = 10
      }

      stickiness {
        enabled  = false
        duration = 60
      }
    }
  }
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

# Auto Scaling Group with Mixed Instances Policy (On-Demand Base + Spot Cost Optimization)
# Note: min_size = 0 and desired_capacity = 0 in lab mode so zero EC2 instances accrue charges.
resource "aws_autoscaling_group" "app" {
  name                      = "rahbar-app-asg"
  min_size                  = 0
  max_size                  = 4
  desired_capacity          = 0
  health_check_type         = "EC2"
  health_check_grace_period = 120
  vpc_zone_identifier       = slice(data.aws_subnets.default.ids, 0, min(3, length(data.aws_subnets.default.ids)))

  mixed_instances_policy {
    instances_distribution {
      on_demand_base_capacity                  = 1
      on_demand_percentage_above_base_capacity = 25
      spot_allocation_strategy                 = "price-capacity-optimized"
    }

    launch_template {
      launch_template_specification {
        launch_template_id = aws_launch_template.app.id
        version            = "$Latest"
      }

      override {
        instance_type     = "t3.micro"
        weighted_capacity = "1"
      }

      override {
        instance_type     = "t3a.micro"
        weighted_capacity = "1"
      }
    }
  }


  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 90
      instance_warmup        = 60
      auto_rollback          = true
    }
    triggers = ["tag"]
  }

  tag {
    key                 = "Name"
    value               = "rahbar-asg-app-node"
    propagate_at_launch = true
  }

  tag {
    key                 = "Project"
    value               = "aws-architect-project"
    propagate_at_launch = true
  }
}

# Target Tracking Scaling Policy (Maintains Average CPU Utilization at 70%)
resource "aws_autoscaling_policy" "cpu_target" {
  name                   = "rahbar-cpu-70-target-tracking"
  autoscaling_group_name = aws_autoscaling_group.app.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = 70.0
  }
}

# Scheduled Scaling Policy (Scales up before morning logistics dispatch peak)
resource "aws_autoscaling_schedule" "morning_peak" {
  scheduled_action_name  = "rahbar-morning-dispatch-scale-up"
  min_size               = 0
  max_size               = 4
  desired_capacity       = 0
  recurrence             = "0 1 * * MON-FRI"
  autoscaling_group_name = aws_autoscaling_group.app.name
}

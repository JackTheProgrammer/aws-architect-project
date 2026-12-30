# Alarm 1: Canary 5xx Error Spike Guardrail (Triggers Canary Rollback Runbook)
resource "aws_cloudwatch_metric_alarm" "canary_5xx_spike" {
  alarm_name          = "rahbar-c9-canary-5xx-spike"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "HTTPCode_Target_5XX_Count"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Sum"
  threshold           = 5
  alarm_description   = "Triggers immediate canary rollback (100% v1 / 0% v2) if 5xx errors exceed 5/min."
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = aws_lb.app.arn_suffix
    TargetGroup  = aws_lb_target_group.v2_canary.arn_suffix
  }

  tags = var.tags
}

# Alarm 2: Unhealthy Target Host Count (Verifies ALB + ASG Self-Healing Detection)
resource "aws_cloudwatch_metric_alarm" "unhealthy_hosts" {
  alarm_name          = "rahbar-c9-unhealthy-targets"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "UnHealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Maximum"
  threshold           = 1
  alarm_description   = "Alerts when any ALB target fails /health checks and triggers ASG instance replacement."
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = aws_lb.app.arn_suffix
    TargetGroup  = aws_lb_target_group.v1_stable.arn_suffix
  }

  tags = var.tags
}

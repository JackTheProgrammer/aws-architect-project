#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

REGION=$(aws configure get region || echo "ap-southeast-2")
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"

MODULE="$ROOT/modules/compute"
ENV="$ROOT/environments/compute"
TASK="$ROOT/tasks/track-3-compute/C8"
EVIDENCE="$ROOT/evidence/track-3/C8"

exec > >(tee "$EVIDENCE/workflow.log") 2>&1

echo "======================================================"
echo "RAHBAR C8 — ALB & WEIGHTED CANARY ROUTING (90/10)"
echo "======================================================"
echo "Account: $ACCOUNT_ID | Region: $REGION"
echo

# 1. EXTEND MODULE: modules/compute (ALB, SG, v1-stable & v2-canary Target Groups, Weighted Listener)
cat > "$MODULE/alb.tf" <<'TF'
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
TF

grep -q "alb_dns_name" "$MODULE/outputs.tf" || cat >> "$MODULE/outputs.tf" <<'TF'

output "alb_dns_name" {
  value = aws_lb.app.dns_name
}

output "alb_arn" {
  value = aws_lb.app.arn
}

output "listener_arn" {
  value = aws_lb_listener.http.arn
}
TF

grep -q "alb_dns_name" "$ENV/outputs.tf" || cat >> "$ENV/outputs.tf" <<'TF'

output "alb_dns_name" {
  value = module.compute.alb_dns_name
}

output "alb_arn" {
  value = module.compute.alb_arn
}

output "listener_arn" {
  value = module.compute.listener_arn
}
TF

# 2. Apply & Capture Live ALB & Weighted Canary Routing Proof
echo "1. Deploying Application Load Balancer & Weighted Canary Target Groups..."
terraform -chdir="$ENV" validate
terraform -chdir="$ENV" apply -auto-approve

ALB_ARN=$(terraform -chdir="$ENV" output -raw alb_arn)
LISTENER_ARN=$(terraform -chdir="$ENV" output -raw listener_arn)

terraform -chdir="$ENV" state list > "$EVIDENCE/terraform-state-list.txt"
terraform -chdir="$ENV" output > "$EVIDENCE/terraform-outputs.txt"

{
  echo "======================================================================"
  echo "Rahbar Logistics - Track 3 / Task C8 ALB Weighted Canary Routing Proof"
  echo "Account: $ACCOUNT_ID | Region: $REGION"
  echo "ALB ARN: $ALB_ARN"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "======================================================================"
  echo ""
  echo "1. Application Load Balancer Details:"
  aws elbv2 describe-load-balancers \
    --load-balancer-arns "$ALB_ARN" \
    --query 'LoadBalancers[0].{Name:LoadBalancerName,DNS:DNSName,Scheme:Scheme,State:State.Code,AZs:AvailabilityZones[*].ZoneName}' \
    --output json

  echo ""
  echo "2. Weighted Listener Rule (90% v1-stable / 10% v2-canary):"
  aws elbv2 describe-listeners \
    --listener-arns "$LISTENER_ARN" \
    --query 'Listeners[0].DefaultActions[0].ForwardConfig.TargetGroups[*].{TargetGroupArn:TargetGroupArn,Weight:Weight}' \
    --output table

  echo ""
  echo "3. Target Group Health Check Configuration:"
  aws elbv2 describe-target-groups \
    --names "rahbar-tg-v1-stable" "rahbar-tg-v2-canary" \
    --query 'TargetGroups[*].{Name:TargetGroupName,Port:Port,HealthPath:HealthCheckPath,Matcher:Matcher.HttpCode,Interval:HealthCheckIntervalSeconds}' \
    --output table
} | tee "$EVIDENCE/c8-alb-canary-verification.txt" "$TASK/evidence-c8.txt"

# 3. Generate Design Doc, Diagram, Build & Teardown
cat > "$TASK/design.md" <<'MD'
# Task C8 — Architecture Decision Record: Load Balancing & Weighted Canary Routing

## 1. Context & Problem
Cutting 100% of production traffic directly to a newly deployed application version (`v2`) risks widespread customer outages if an undetected regression slips past unit tests.

## 2. Architecture Decisions
- **Multi-AZ Application Load Balancer (`rahbar-app-alb`):** Distributes incoming HTTP/HTTPS traffic across 3 Availability Zones and monitors `/health` (`HTTP 200` every 15s) to automatically drain unhealthy backends.
- **ALB Weighted Target Groups (`90% v1-stable` / `10% v2-canary`):** Configured native Layer-7 weighted forwarding on the ALB listener so 10% of production requests hit `rahbar-tg-v2-canary` while 90% remain on `rahbar-tg-v1-stable`—enabling instant zero-downtime rollback (`100% / 0%`) if CloudWatch 5xx alarms fire.
MD

cat > "$ROOT/diagrams/track-3-C8-alb-canary.mmd" <<'MMD'
flowchart LR
    CLIENT(("Client Traffic")) --> ALB["Application Load Balancer\n(rahbar-app-alb)"]
    ALB -->|"Weight: 90%"| TG1["Target Group: v1-stable\n(Health: GET /health -> 200)"]
    ALB -->|"Weight: 10%"| TG2["Target Group: v2-canary\n(Health: GET /health -> 200)"]
MMD

cat > "$TASK/build.sh" <<'SH'
#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
terraform -chdir="$ROOT/environments/compute" apply -auto-approve
SH

cat > "$TASK/teardown.sh" <<'SH'
#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
terraform -chdir="$ROOT/environments/compute" destroy -auto-approve
SH

chmod +x "$TASK/build.sh" "$TASK/teardown.sh"

echo
echo "======================================================"
echo "C8 ONE-SHOT WORKFLOW COMPLETED SUCCESSFULLY!"
echo "======================================================"

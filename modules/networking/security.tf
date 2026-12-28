# -------------------------------------------------------
# A. Chained Security Groups (ALB -> App -> DB)
# -------------------------------------------------------

# 1. Public ALB Security Group (Allows HTTP/HTTPS from Internet)
resource "aws_security_group" "alb" {
  name        = "rahbar-sg-alb"
  description = "Allows inbound HTTP/HTTPS from internet to ALB"
  vpc_id      = aws_vpc.this.id

  ingress {
    description = "HTTPS from Internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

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

  tags = merge(var.tags, { Name = "rahbar-sg-alb" })
}

# 2. Private App Security Group (Accepts traffic ONLY from ALB SG on port 8080)
resource "aws_security_group" "app" {
  name        = "rahbar-sg-app"
  description = "Allows inbound app traffic strictly from ALB SG"
  vpc_id      = aws_vpc.this.id

  ingress {
    description     = "App port 8080 from ALB SG only"
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.tags, { Name = "rahbar-sg-app" })
}

# 3. Isolated DB Security Group (Accepts PostgreSQL 5432 ONLY from App SG)
resource "aws_security_group" "db" {
  name        = "rahbar-sg-db"
  description = "Allows inbound PostgreSQL 5432 strictly from App SG"
  vpc_id      = aws_vpc.this.id

  ingress {
    description     = "PostgreSQL 5432 from App SG only"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }

  egress {
    description = "Allow responses within VPC only"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.vpc_cidr]
  }

  tags = merge(var.tags, { Name = "rahbar-sg-db" })
}

# -------------------------------------------------------
# B. Stateless Subnet NACL for Isolated DB Tier
# -------------------------------------------------------

resource "aws_network_acl" "db" {
  vpc_id     = aws_vpc.this.id
  subnet_ids = aws_subnet.db[*].id

  # Allow inbound PostgreSQL 5432 strictly from App Subnets (10.20.10.0/24 - 10.20.12.0/24)
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.20.8.0/21"
    from_port  = 5432
    to_port    = 5432
  }

  # Allow ephemeral return traffic from App Subnets
  ingress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "10.20.8.0/21"
    from_port  = 1024
    to_port    = 65535
  }

  # Explicit Deny all other inbound traffic (blocks Public tier 10.20.0.0/22)
  ingress {
    protocol   = "-1"
    rule_no    = 200
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  # Allow outbound ephemeral responses to App Subnets
  egress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.20.8.0/21"
    from_port  = 1024
    to_port    = 65535
  }

  # Explicit Deny all other outbound traffic
  egress {
    protocol   = "-1"
    rule_no    = 200
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = merge(var.tags, { Name = "rahbar-nacl-isolated-db" })
}

# -------------------------------------------------------
# C. VPC Flow Logs (REJECT + ACCEPT Traffic Auditing)
# -------------------------------------------------------

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/rahbar-flow-logs"
  retention_in_days = 7
  tags              = var.tags
}

resource "aws_iam_role" "flow_logs_role" {
  name = "Rahbar-N4-VPC-FlowLogs-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "vpc-flow-logs.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = var.tags
}

resource "aws_iam_role_policy" "flow_logs_policy" {
  name = "Rahbar-N4-VPC-FlowLogs-Policy"
  role = aws_iam_role.flow_logs_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:PutLogEvents",
        "logs:DescribeLogGroups",
        "logs:DescribeLogStreams"
      ]
      Resource = "*"
    }]
  })
}

resource "aws_flow_log" "this" {
  iam_role_arn    = aws_iam_role.flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.this.id

  tags = merge(var.tags, { Name = "rahbar-vpc-flow-log" })
}

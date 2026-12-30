# Resolve latest official Amazon Linux 2023 x86_64 AMI dynamically via EC2 DescribeImages
data "aws_ami" "al2023_ami" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023*-kernel-6.1-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_launch_template" "app" {
  name_prefix            = "rahbar-app-lt-"
  image_id               = data.aws_ami.al2023_ami.id
  instance_type          = "t3.micro"
  update_default_version = true

  iam_instance_profile {
    name = "Rahbar-I3-notes-api-Profile"
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  monitoring {
    enabled = true
  }

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = 20
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  user_data = base64encode(<<-USERDATA
    #!/bin/bash
    set -euxo pipefail
    dnf update -y
    dnf install -y python3
    mkdir -p /opt/rahbar-app
    cat << 'PY' > /opt/rahbar-app/server.py
    from http.server import BaseHTTPRequestHandler, HTTPServer
    import json

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path == "/health":
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.end_headers()
                self.wfile.write(json.dumps({"status": "healthy", "version": "v1"}).encode())
            else:
                self.send_response(200)
                self.end_headers()
                self.wfile.write(b"Rahbar Logistics App v1")

    HTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
    PY
    nohup python3 /opt/rahbar-app/server.py >/var/log/rahbar-app.log 2>&1 &
  USERDATA
  )

  tag_specifications {
    resource_type = "instance"
    tags = merge(var.tags, {
      Name = "rahbar-app-node"
      Tier = "private-app"
    })
  }

  tag_specifications {
    resource_type = "volume"
    tags = merge(var.tags, {
      Name = "rahbar-app-root-vol"
    })
  }

  tags = merge(var.tags, {
    Name = "rahbar-app-launch-template"
  })
}

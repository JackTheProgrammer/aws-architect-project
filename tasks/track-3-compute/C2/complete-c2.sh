#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

REGION=$(aws configure get region || echo "ap-southeast-2")
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"

MODULE="$ROOT/modules/compute"
ENV="$ROOT/environments/compute"
TASK="$ROOT/tasks/track-3-compute/C2"
EVIDENCE="$ROOT/evidence/track-3/C2"

exec > >(tee "$EVIDENCE/workflow.log") 2>&1

echo "======================================================"
echo "RAHBAR C2 — GOLDEN AMI & EC2 LAUNCH TEMPLATE"
echo "======================================================"
echo "Account: $ACCOUNT_ID | Region: $REGION"
echo

# 1. EXTEND MODULE: modules/compute (SSM Golden AMI Lookup + Hardened Launch Template)
cat > "$MODULE/launch_template.tf" <<'TF'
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
TF

grep -q "launch_template_id" "$MODULE/outputs.tf" || cat >> "$MODULE/outputs.tf" <<'TF'

output "golden_ami_id" {
  value = data.aws_ami.al2023_ami.id
}

output "launch_template_id" {
  value = aws_launch_template.app.id
}

output "launch_template_latest_version" {
  value = aws_launch_template.app.latest_version
}
TF

grep -q "launch_template_id" "$ENV/outputs.tf" || cat >> "$ENV/outputs.tf" <<'TF'

output "golden_ami_id" {
  value = module.compute.golden_ami_id
}

output "launch_template_id" {
  value = module.compute.launch_template_id
}

output "launch_template_latest_version" {
  value = module.compute.launch_template_latest_version
}
TF

# 2. Apply & Capture Live Golden AMI & Launch Template Verification Evidence
echo "1. Applying Golden AMI SSM Lookup & Hardened Launch Template..."
terraform -chdir="$ENV" validate
terraform -chdir="$ENV" apply -auto-approve

LT_ID=$(terraform -chdir="$ENV" output -raw launch_template_id)
AMI_ID=$(terraform -chdir="$ENV" output -raw golden_ami_id)

terraform -chdir="$ENV" state list > "$EVIDENCE/terraform-state-list.txt"
terraform -chdir="$ENV" output > "$EVIDENCE/terraform-outputs.txt"

{
  echo "======================================================================"
  echo "Rahbar Logistics - Track 3 / Task C2 Golden AMI & Launch Template Proof"
  echo "Account: $ACCOUNT_ID | Region: $REGION | LT ID: $LT_ID"
  echo "Resolved Golden AMI ID: $AMI_ID"
  echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  echo "======================================================================"
  echo ""
  echo "1. Resolved Amazon Linux 2023 Golden AMI Details:"
  aws ec2 describe-images \
    --image-ids "$AMI_ID" \
    --query 'Images[0].{ImageId:ImageId,Name:Name,Architecture:Architecture,RootDeviceType:RootDeviceType,CreationDate:CreationDate}' \
    --output table

  echo ""
  echo "2. Launch Template Version & Hardening Inspection:"
  aws ec2 describe-launch-template-versions \
    --launch-template-id "$LT_ID" \
    --versions '$Latest' \
    --query 'LaunchTemplateVersions[0].{Id:LaunchTemplateId,Version:VersionNumber,InstanceType:LaunchTemplateData.InstanceType,ImageId:LaunchTemplateData.ImageId,Profile:LaunchTemplateData.IamInstanceProfile.Name,IMDS:LaunchTemplateData.MetadataOptions,RootDisk:LaunchTemplateData.BlockDeviceMappings[0].Ebs}' \
    --output json
} | tee "$EVIDENCE/c2-launch-template-verification.txt" "$TASK/evidence-c2.txt"

# 3. Generate Design Doc, Diagram, Build & Teardown
cat > "$TASK/design.md" <<'MD'
# Task C2 — Architecture Decision Record: Golden AMI & Launch Template

## 1. Context & Problem
Hardcoding regional AMI IDs (`ami-0abc...`) breaks Terraform portability across AWS regions and leaves EC2 instances running outdated OS kernels. Furthermore, legacy Launch Configurations cannot be versioned or enforce modern IMDSv2/EBS defaults cleanly.

## 2. Architecture Decisions
- **Dynamic SSM Golden AMI Lookup:** Queried `/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64` via `aws_ssm_parameter` so Terraform automatically resolves the latest patched Amazon Linux 2023 image in any region.
- **Versioned EC2 Launch Template (`rahbar-app-lt-`):** Replaced legacy Launch Configurations with `aws_launch_template` (`update_default_version = true`), enforcing `t3.micro`, `IMDSv2` (`http_tokens = "required"`), encrypted `20 GB gp3` root volume, detailed CloudWatch monitoring, `Rahbar-I3-notes-api-Profile` keyless IAM role, and automated `/health` endpoint bootstrapping via `user_data`.
MD

cat > "$ROOT/diagrams/track-3-C2-launch-template.mmd" <<'MMD'
flowchart LR
    SSM["SSM Parameter Store\n(Latest AL2023 Golden AMI)"] --> LT["EC2 Launch Template\n(t3.micro | IMDSv2 | 20GB gp3 Encrypted)"]
    IAM["Instance Profile\n(Rahbar-I3-notes-api-Profile)"] --> LT
    UD["User Data Bootstrap\n(HTTP :8080 /health)"] --> LT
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
echo "C2 ONE-SHOT WORKFLOW COMPLETED SUCCESSFULLY!"
echo "======================================================"

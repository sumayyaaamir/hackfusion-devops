# Option 1: a server that Ansible sets up, same playbook as on Oracle Cloud.
data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

resource "aws_key_pair" "admin" {
  key_name_prefix = "hackfusion-"
  public_key      = var.ssh_public_key
}

# This is the public web server, so it needs a public address. The security
# group decides what can reach it.
resource "aws_instance" "app" { # NOSONAR
  ami                    = data.aws_ssm_parameter.ubuntu.value
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.ec2.id]
  key_name               = aws_key_pair.admin.key_name

  metadata_options {
    http_tokens = "required"
  }
  root_block_device {
    encrypted = true
  }
  tags = { Name = "hackfusion-app" }

  lifecycle {
    ignore_changes = [ami]
  }
}

output "ec2_url" {
  value = "http://${aws_instance.app.public_ip}"
}

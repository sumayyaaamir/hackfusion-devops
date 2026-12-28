# Checks the AWS plan without an AWS account: the provider is mocked.
mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["ap-south-1a"]
    }
  }
}

variables {
  registry       = "ghcr.io/example/hackfusion-devops"
  ssh_public_key = "ssh-ed25519 AAAA example"
  admin_cidr     = "203.0.113.7/32"
}

run "plan" {
  command = plan

  assert {
    condition = alltrue([
      for rule in aws_security_group.ec2.ingress :
      !contains(rule.cidr_blocks, "0.0.0.0/0") if rule.from_port == 22
    ])
    error_message = "SSH must not be open to the internet."
  }

  assert {
    condition     = aws_ecs_service.app.launch_type == "FARGATE"
    error_message = "The ECS service must run on Fargate."
  }

  assert {
    condition     = aws_instance.app.instance_type == "t3.micro"
    error_message = "The EC2 server must stay on a small instance type."
  }
}

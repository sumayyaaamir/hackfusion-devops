# Option 2: the same three containers on ECS Fargate, without a server to manage.
# The database here lives as long as the task; use RDS for data that must stay.
locals {
  secrets = toset(["DB_PASSWORD", "SECRET_KEY", "ADMIN_PASSWORD"])
}

resource "random_password" "secret" {
  for_each = local.secrets
  length   = 32
  special  = false
}

resource "aws_ssm_parameter" "secret" {
  for_each = local.secrets
  name     = "/hackfusion/${each.key}"
  type     = "SecureString"
  value    = random_password.secret[each.key].result
}

resource "aws_iam_role" "execution" {
  name_prefix = "hackfusion-ecs-"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "execution" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "read_secrets" {
  role = aws_iam_role.execution.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "ssm:GetParameters"
      Resource = [for parameter in aws_ssm_parameter.secret : parameter.arn]
    }]
  })
}

resource "aws_ecs_cluster" "main" {
  name = "hackfusion"
}

resource "aws_ecs_task_definition" "app" {
  family                   = "hackfusion"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 512
  memory                   = 1024
  execution_role_arn       = aws_iam_role.execution.arn

  container_definitions = jsonencode([
    {
      name      = "database"
      image     = "${var.registry}/database:${var.image_tag}"
      essential = true
      environment = [
        { name = "POSTGRES_DB", value = "hackfusion" },
        { name = "POSTGRES_USER", value = "hackfusion" },
      ]
      secrets = [{ name = "POSTGRES_PASSWORD", valueFrom = aws_ssm_parameter.secret["DB_PASSWORD"].arn }]
      healthCheck = {
        command = ["CMD-SHELL", "pg_isready -h 127.0.0.1 -U hackfusion"]
      }
    },
    {
      name        = "backend"
      image       = "${var.registry}/backend:${var.image_tag}"
      essential   = true
      environment = [{ name = "DB_HOST", value = "127.0.0.1" }]
      secrets     = [for name in local.secrets : { name = name, valueFrom = aws_ssm_parameter.secret[name].arn }]
      dependsOn   = [{ containerName = "database", condition = "HEALTHY" }]
    },
    {
      name         = "frontend"
      image        = "${var.registry}/frontend:${var.image_tag}"
      essential    = true
      environment  = [{ name = "BACKEND_HOST", value = "127.0.0.1:5000" }]
      portMappings = [{ containerPort = 8080 }]
      dependsOn    = [{ containerName = "backend", condition = "START" }]
    },
  ])
}

resource "aws_ecs_service" "app" {
  name            = "hackfusion"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.app.arn
  desired_count   = 1
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = [aws_subnet.public.id]
    security_groups  = [aws_security_group.ecs.id]
    assign_public_ip = true
  }
}

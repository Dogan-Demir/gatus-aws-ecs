resource "aws_ecs_cluster" "gatus-cluster" {
  name = var.cluster_name
}

resource "aws_ecs_task_definition" "gatus-task" {
  family = var.service_name
  container_definitions = jsonencode([
    {
      name      = "gatus"
      image     = "${var.ecr_repo}:${var.image_tag}"
      cpu       = var.cpu_amount
      memory    = var.memory_amount
      essential = true
      portMappings = [{
        containerPort = var.container_port
        hostPort      = var.container_port
      }]
      "logConfiguration" : {
        "logDriver" : "awslogs"
        "options" : {
          "awslogs-group" : "/ecs/gatus"
          "awslogs-region" : "eu-west-2"
          "awslogs-stream-prefix" : "ecs"
        }
      }

    }
  ])

  cpu                      = var.cpu_amount
  memory                   = var.memory_amount
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }
  execution_role_arn = aws_iam_role.ecs_task_execution_role.arn
}

resource "aws_iam_role" "ecs_task_execution_role" {
  name = "gatus-ecs-execution-role"
  assume_role_policy = jsonencode({

    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Sid    = ""
      Principal = {
        Service = "ecs-tasks.amazonaws.com"
      }
    }]

  })

}
resource "aws_iam_role_policy_attachment" "ecs_task_execution_attachment" {
  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_cloudwatch_log_group" "gatus" {
  name              = "/ecs/gatus"
  retention_in_days = 7
}

# The ecs service 

resource "aws_ecs_service" "gatus-service" {
  name    = var.service_name
  cluster = aws_ecs_cluster.gatus-cluster.id
  lifecycle {
    ignore_changes = [task_definition]
  }
  task_definition = aws_ecs_task_definition.gatus-task.arn
  desired_count   = var.desired_task_count
  launch_type     = "FARGATE"
  network_configuration {
    subnets          = [var.subnet_a, var.subnet_b]
    security_groups  = [var.ecs_sg]
    assign_public_ip = true
  }
  load_balancer {
    target_group_arn = var.target_group_arn
    container_name   = "gatus"
    container_port   = var.container_port
  }
}
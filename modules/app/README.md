# Application Module

This module handles containerized application deployment on AWS ECS using ECR for image storage and Application Load Balancer for traffic routing.

## Overview

The application module:
- Creates ECR repositories for Docker images
- Builds and pushes Docker images
- Creates ECS task definitions and services
- Configures ALB target groups and listener rules
- Manages application secrets and environment variables

## Architecture Flow

```
Source Code → Docker Build → ECR Push → ECS Task → ALB Target Group
                                           ↓
                               Security Groups + Subnets
                                           ↓
                                    Service Discovery
```

## Resources Created

### Container Registry
- **ECR Repository**: Stores Docker images
- **ECR Authorization**: Docker login credentials

### Container Orchestration  
- **ECS Task Definition**: Container specifications
- **ECS Service**: Manages task instances
- **Target Group**: Routes traffic to healthy tasks
- **Listener Rule**: ALB routing configuration

### Build Process
- **Docker Build**: Creates container image
- **Docker Push**: Uploads to ECR
- **Local Exec**: Terraform provisioners for Docker commands

## Variables

| Name | Type | Description | Default |
|------|------|-------------|---------|
| `ecr_repository_name` | `string` | Name of ECR repository | Required |
| `app_path` | `string` | Path to application source code | Required |
| `image_version` | `string` | Docker image version tag | Required |
| `app_name` | `string` | Application name | Required |
| `port` | `number` | Container port | Required |
| `is_public` | `bool` | Assign public IP to tasks | `true` |
| `path_pattern` | `string` | ALB routing path pattern | Required |
| `healthcheck_path` | `string` | Health check endpoint | `"/*"` |
| `lb_priority` | `number` | ALB listener rule priority | Required |
| `secrets` | `list(map(any))` | Environment secrets from Secrets Manager | Required |
| `envars` | `list(map(any))` | Environment variables | Required |
| `execution_role_arn` | `string` | ECS execution role ARN | Required |
| `subnets` | `list(string)` | VPC subnet IDs | Required |
| `app_security_group_id` | `string` | Security group for applications | Required |
| `cluster_arn` | `string` | ECS cluster ARN | Required |
| `vpc_id` | `string` | VPC ID | Required |
| `alb_listener_arn` | `string` | ALB listener ARN | Required |

## Application Structure

The module expects applications to be organized under `modules/app/apps/`:

```
modules/app/apps/
├── api/
│   ├── app.py
│   ├── Dockerfile
│   └── requirements.txt
├── ui/
│   ├── index.html
│   ├── script.js
│   └── package.json
└── templates/
    └── ui.tftpl
```

## Docker Image Management

### Build Process
1. **Login**: Authenticate with ECR using temporary credentials
2. **Build**: Create Docker image using application source
3. **Tag**: Apply version and latest tags
4. **Push**: Upload to ECR repository

### Image Versioning
- Version tags: `{image_version}` (e.g., "1.0.1")
- Latest tag: Always updated with current build
- Triggers: Rebuild when `image_version` changes

## ECS Configuration

### Task Definition
```hcl
resource "aws_ecs_task_definition" "test" {
  family                   = "${var.app_name}-task"
  requires_compatibilities = ["FARGATE"]
  network_mode            = "awsvpc"
  cpu                     = 256
  memory                  = 512
  execution_role_arn      = var.execution_role_arn
  
  container_definitions = jsonencode([
    {
      name      = var.app_name
      image     = "${ecr_url}:${var.image_version}"
      essential = true
      secrets   = var.secrets
      environment = var.envars
      portMappings = [
        {
          containerPort = var.port
          hostPort      = var.port
        }
      ]
    }
  ])
}
```

### Service Configuration
- **Launch Type**: Fargate (serverless containers)
- **Desired Count**: 1 (can be scaled)
- **Network**: awsvpc mode with security groups
- **Load Balancer**: Integrated with ALB target group

## Load Balancer Integration

### Target Group
- **Protocol**: HTTP
- **Target Type**: IP (required for Fargate)
- **Health Checks**: Configurable path and settings

### Listener Rules
- **Priority**: Determines routing order (lower = higher priority)
- **Path Pattern**: Routes requests matching pattern
- **Action**: Forward to target group

## Secrets and Environment Variables

### Secrets Management
```hcl
secrets = [
  {
    name      = "API_KEY"
    valueFrom = "arn:aws:secretsmanager:region:account:secret:name"
  }
]
```

### Environment Variables
```hcl
envars = [
  {
    name  = "APP_ENV"
    value = "production"
  }
]
```

## Usage Examples

### API Application
```hcl
module "api" {
  source                = "./modules/app"
  ecr_repository_name   = "my-api"
  app_path              = "api"
  image_version         = "1.0.0"
  app_name              = "api"
  port                  = 5000
  path_pattern          = "/api/*"
  lb_priority           = 10
  healthcheck_path      = "/api/health"
  secrets = [
    {
      name      = "DATABASE_URL"
      valueFrom = aws_secretsmanager_secret.db.arn
    }
  ]
  envars = [
    {
      name  = "LOG_LEVEL"
      value = "INFO"
    }
  ]
  # ... other required variables
}
```

### Frontend Application
```hcl
module "ui" {
  source              = "./modules/app"
  ecr_repository_name = "my-ui"
  app_path            = "ui"
  image_version       = "1.0.0"
  app_name            = "ui"
  port                = 80
  path_pattern        = "/*"
  lb_priority         = 20
  secrets             = [{}]
  envars              = [{}]
  # ... other required variables
}
```

## Health Checks

The module configures ALB target group health checks:

```hcl
health_check {
  enabled             = true
  healthy_threshold   = 2
  interval            = 30
  matcher            = "200"
  path               = var.healthcheck_path
  port               = "traffic-port"
  protocol           = "HTTP"
  timeout            = 5
  unhealthy_threshold = 2
}
```

## Troubleshooting

### Common Issues

1. **Docker Build Failures**
   - Check Dockerfile syntax
   - Verify build context path
   - Ensure dependencies are available

2. **ECR Push Errors**
   - Verify AWS credentials
   - Check ECR repository permissions
   - Ensure repository exists

3. **ECS Task Start Failures**
   - Check CloudWatch logs
   - Verify security group rules
   - Check resource limits (CPU/memory)

4. **Health Check Failures**
   - Verify health check path exists
   - Check application startup time
   - Ensure correct port configuration

### Debugging Commands

```bash
# View ECR repositories
aws ecr describe-repositories

# Check ECS service status
aws ecs describe-services --cluster <cluster> --services <service>

# View task logs
aws logs describe-log-groups --log-group-name-prefix "/aws/ecs"

# Test health endpoint
curl http://<alb-dns>/<health-path>

# Check target group health
aws elbv2 describe-target-health --target-group-arn <tg-arn>
```

## Best Practices

1. **Image Tagging**: Use semantic versioning for images
2. **Resource Limits**: Set appropriate CPU and memory limits
3. **Health Checks**: Implement proper health check endpoints
4. **Secrets**: Never hardcode sensitive values
5. **Logging**: Configure proper log retention and monitoring
6. **Security**: Use least-privilege IAM roles
7. **Scaling**: Configure auto-scaling based on metrics
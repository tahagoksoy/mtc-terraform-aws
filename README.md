# Terraform AWS ECS Infrastructure

A complete Infrastructure as Code (IaC) solution for deploying a containerized Terraform Quiz application on AWS using ECS Fargate, Application Load Balancer, and ECR.

## 📋 Overview

This project deploys a modern web application consisting of:

- **Frontend (UI)**: React-based quiz interface served by Nginx
- **Backend (API)**: Flask REST API with OpenAI integration
- **Infrastructure**: AWS ECS Fargate, ALB, ECR, VPC, and Security Groups

## 🏗️ Architecture

```
Internet → ALB → ECS Services → ECR Images
                   ↓
                VPC with Public Subnets
                   ↓
                Security Groups
                   ↓
                Secrets Manager (OpenAI API Key)
```

### Components

- **Application Load Balancer (ALB)**: Routes traffic to appropriate services
- **ECS Fargate**: Runs containerized applications
- **ECR**: Stores Docker images
- **VPC**: Network isolation with public subnets
- **Security Groups**: Network access control
- **Secrets Manager**: Secure API key storage
- **IAM Roles**: ECS execution permissions

## 📁 Project Structure

```
.
├── main.tf                 # Root configuration and app definitions
├── providers.tf           # AWS provider configuration
├── backends.tf            # Terraform state backend
├── dev.s3.tfbackend      # Development backend config
├── prod.s3.tfbackend     # Production backend config
└── modules/
    ├── infra/            # Infrastructure module
    │   ├── main.tf       # VPC, ALB, ECS cluster, IAM
    │   ├── sg.tf         # Security groups
    │   ├── variables.tf  # Input variables
    │   └── outputs.tf    # Output values
    └── app/              # Application module
        ├── main.tf       # ECR, ECS service, target group
        ├── variables.tf  # Input variables
        └── apps/         # Application source code
            ├── api/      # Flask API application
            ├── ui/       # Frontend application
            └── templates/ # Dockerfile templates
```

## 🚀 Quick Start

### Prerequisites

- AWS CLI configured with appropriate credentials
- Docker installed and running
- Terraform >= 1.0
- OpenAI API key

### 1. Clone and Setup

```bash
git clone <repository-url>
cd mtc-terraform-aws
```

### 2. Configure Backend

Choose your environment and initialize:

```bash
# For development
terraform init -backend-config=dev.s3.tfbackend

# For production
terraform init -backend-config=prod.s3.tfbackend
```

### 3. Set Variables

Create a `terraform.tfvars` file:

```hcl
openai_api_key = "your-openai-api-key-here"
```

### 4. Deploy

```bash
# Plan the deployment
terraform plan

# Apply the infrastructure
terraform apply
```

### 5. Access Application

After deployment completes, access your application at:
```
http://<alb-dns-name>
```

The ALB DNS name will be displayed in the Terraform output.

## 🔧 Configuration

### Application Configuration

Applications are defined in `main.tf` under the `locals.apps` block:

```hcl
locals {
  apps = {
    ui = {
      ecr_repository_name = "ui"
      app_path            = "ui"
      image_version       = "1.0.1"
      app_name            = "ui"
      port                = 80
      is_public           = true
      path_pattern        = "/*"
      lb_priority         = 20
      healthcheck_path    = "/*"
      secrets             = [{}]
      envars              = [{}]
    }
    api = {
      ecr_repository_name = "api"
      app_path            = "api"
      image_version       = "1.0.1"
      app_name            = "api"
      port                = 5000
      is_public           = true
      path_pattern        = "/api/*"
      lb_priority         = 10
      healthcheck_path    = "/api/healthcheck"
      secrets             = [{ name = "OPENAI_API_KEY", valueFrom = aws_secretsmanager_secret.openai_api_key.arn }]
      envars              = [{}]
    }
  }
}
```

### Infrastructure Configuration

The infrastructure module accepts these variables:

- `vpc_cidr`: VPC CIDR block (default: "10.0.0.0/16")
- `num_subnets`: Number of public subnets (default: 3)
- `allowed_ips`: IP addresses allowed to access ALB (default: ["0.0.0.0/0"])

### Environment Variables

| Variable | Description | Required |
|----------|-------------|----------|
| `openai_api_key` | OpenAI API key for quiz functionality | Yes |

## 📊 Application Features

### Terraform Quiz Application

- **Question Generation**: Uses OpenAI GPT-4 to generate Terraform trivia questions
- **Answer Evaluation**: AI-powered feedback on user answers
- **Web Interface**: Clean, responsive UI using Tailwind CSS
- **Health Checks**: Monitoring endpoints for both services

### API Endpoints

- `GET /api/question` - Fetch a new Terraform question
- `POST /api/submit` - Submit answer and get feedback
- `GET /api/healthcheck` - Health check endpoint

## 🔒 Security

### Network Security
- VPC with isolated subnets
- Security groups with minimal required access
- ALB-to-ECS communication only
- HTTPS termination at ALB level (configurable)

### Secrets Management
- OpenAI API key stored in AWS Secrets Manager
- ECS tasks retrieve secrets securely
- No hardcoded sensitive values

### IAM Policies
- Minimal required permissions for ECS execution
- Separate execution role for tasks
- Secrets Manager access policy

## 🚦 Monitoring and Health Checks

- **Application Health**: Health check endpoints for each service
- **Infrastructure Health**: ALB target group health checks
- **Container Health**: ECS service health monitoring

## 📈 Scaling

The infrastructure supports horizontal scaling:

- **ECS Services**: Modify `desired_count` in task definitions
- **Subnets**: Increase `num_subnets` for more availability zones
- **Load Balancer**: Automatically handles increased traffic

## 🗂️ Backends

### Development Environment
```hcl
# dev.s3.tfbackend
bucket = "your-dev-state-bucket"
key    = "dev/terraform.tfstate"
region = "us-east-1"
```

### Production Environment
```hcl
# prod.s3.tfbackend
bucket = "your-prod-state-bucket"
key    = "prod/terraform.tfstate"
region = "us-east-1"
```

## 🧹 Cleanup

To destroy the infrastructure:

```bash
terraform destroy
```

⚠️ **Warning**: This will delete all resources including container images in ECR.

## 📝 Development

### Adding New Applications

1. Add application configuration to `locals.apps`
2. Create application source code in `modules/app/apps/`
3. Configure Dockerfile and dependencies
4. Update load balancer priorities and path patterns

### Modifying Infrastructure

- Edit variables in `modules/infra/variables.tf`
- Update resource configurations in `modules/infra/main.tf`
- Modify security group rules in `modules/infra/sg.tf`

## 🐛 Troubleshooting

### Common Issues

1. **Docker Build Failures**: Ensure Docker is running and images build locally
2. **ECR Push Errors**: Verify AWS credentials and ECR repository permissions
3. **ECS Task Failures**: Check CloudWatch logs for application errors
4. **ALB Health Checks**: Verify health check paths and application responses

### Debugging Commands

```bash
# Check ECS service status
aws ecs describe-services --cluster mtc-ecs-cluster --services ui-service api-service

# View task logs
aws logs tail --follow /aws/ecs/mtc-ecs

# Test health endpoints
curl http://<alb-dns>/api/healthcheck
```

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🏷️ Tags

- Infrastructure as Code
- AWS ECS
- Terraform
- Docker
- Flask
- React
- OpenAI
- Application Load Balancer
- Container Orchestration
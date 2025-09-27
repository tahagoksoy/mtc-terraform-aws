# Deployment Guide

This guide provides detailed instructions for deploying and managing the Terraform AWS ECS infrastructure.

## Prerequisites

### Required Tools
- **AWS CLI** v2.0+
- **Terraform** v1.0+
- **Docker** v20.0+
- **Git** for version control

### AWS Permissions

Your AWS user/role needs the following permissions:
- EC2 (VPC, subnets, security groups, ALB)
- ECS (clusters, services, task definitions)
- ECR (repositories, image management)
- IAM (roles, policies)
- Secrets Manager (secrets, versions)
- S3 (for Terraform state)

### Setup AWS CLI

```bash
# Configure AWS credentials
aws configure

# Or use environment variables
export AWS_ACCESS_KEY_ID="your-access-key"
export AWS_SECRET_ACCESS_KEY="your-secret-key"
export AWS_DEFAULT_REGION="us-east-1"
```

## Environment Setup

### 1. Backend Configuration

#### Development Environment
```bash
# Initialize with development backend
terraform init -backend-config=dev.s3.tfbackend
```

#### Production Environment
```bash
# Initialize with production backend
terraform init -backend-config=prod.s3.tfbackend
```

#### Custom Backend
Create your own backend configuration:
```hcl
# custom.s3.tfbackend
bucket       = "your-terraform-state-bucket"
key          = "path/to/terraform.tfstate"
region       = "us-east-1"
profile      = "your-aws-profile"
use_lockfile = true
```

### 2. Variable Configuration

Create `terraform.tfvars`:
```hcl
# Required variables
openai_api_key = "sk-your-openai-api-key-here"

# Optional overrides (using module defaults if not specified)
# vpc_cidr = "10.1.0.0/16"
# num_subnets = 2
# allowed_ips = ["203.0.113.0/24"]
```

For sensitive variables, you can also use:
```bash
# Environment variable
export TF_VAR_openai_api_key="your-api-key"

# Or prompt during apply
terraform apply -var="openai_api_key=your-api-key"
```

## Deployment Process

### Step-by-Step Deployment

#### 1. Validate Configuration
```bash
# Format Terraform files
terraform fmt -recursive

# Validate configuration
terraform validate
```

#### 2. Plan Deployment
```bash
# Generate and review execution plan
terraform plan

# Save plan to file for review
terraform plan -out=tfplan
terraform show tfplan
```

#### 3. Apply Changes
```bash
# Apply with auto-approval (use carefully)
terraform apply -auto-approve

# Or apply interactively
terraform apply
```

#### 4. Verify Deployment
```bash
# Get ALB DNS name
terraform output alb_dns_name

# Test application endpoints
curl http://<alb-dns-name>/api/healthcheck
curl http://<alb-dns-name>/
```

### Deployment Phases

The deployment happens in these phases:

1. **Infrastructure Setup** (1-3 minutes)
   - VPC, subnets, security groups
   - ALB, ECS cluster
   - IAM roles and policies

2. **Image Building** (2-5 minutes)
   - Docker image builds for UI and API
   - ECR repository creation
   - Image push to ECR

3. **Service Deployment** (2-4 minutes)
   - ECS task definitions
   - Service creation and startup
   - ALB target registration

4. **Health Checks** (1-2 minutes)
   - Application startup
   - Health check passing
   - Service ready

**Total deployment time: ~6-14 minutes**

## Configuration Management

### Application Updates

#### Version Bumps
Update image versions in `main.tf`:
```hcl
locals {
  apps = {
    ui = {
      # ... other config
      image_version = "1.0.2"  # Increment version
    }
    api = {
      # ... other config
      image_version = "1.0.2"  # Increment version
    }
  }
}
```

Then apply:
```bash
terraform apply
```

#### Environment Variables
Add or modify environment variables:
```hcl
envars = [
  {
    name  = "LOG_LEVEL"
    value = "DEBUG"
  },
  {
    name  = "FEATURE_FLAG_X"
    value = "enabled"
  }
]
```

#### Secrets Management
Add new secrets:
```hcl
# Create secret in AWS
resource "aws_secretsmanager_secret" "database_url" {
  name = "database_url"
}

# Add to application
secrets = [
  { name = "OPENAI_API_KEY", valueFrom = aws_secretsmanager_secret.openai_api_key.arn },
  { name = "DATABASE_URL", valueFrom = aws_secretsmanager_secret.database_url.arn }
]
```

### Infrastructure Scaling

#### Horizontal Scaling
Increase ECS service desired count:
```hcl
resource "aws_ecs_service" "this" {
  desired_count = 3  # Scale to 3 instances
  # ... other configuration
}
```

#### Vertical Scaling
Modify task resource allocation:
```hcl
resource "aws_ecs_task_definition" "test" {
  cpu    = 512   # Increase from 256
  memory = 1024  # Increase from 512
  # ... other configuration
}
```

#### Network Scaling
Add more subnets:
```hcl
module "infra" {
  source      = "./modules/infra"
  num_subnets = 6  # Increase from 3
  # ... other configuration
}
```

## Environment Management

### Multi-Environment Strategy

#### Workspace-Based
```bash
# Create workspaces
terraform workspace new development
terraform workspace new production

# Switch environments
terraform workspace select development
terraform apply

terraform workspace select production
terraform apply
```

#### Directory-Based
```
environments/
├── dev/
│   ├── main.tf
│   ├── terraform.tfvars
│   └── backend.tf
└── prod/
    ├── main.tf
    ├── terraform.tfvars
    └── backend.tf
```

#### Variable-Based
```hcl
# terraform.tfvars for dev
environment = "dev"
vpc_cidr    = "10.0.0.0/16"

# terraform.tfvars for prod
environment = "prod"
vpc_cidr    = "10.1.0.0/16"
```

## Monitoring and Maintenance

### Health Monitoring

#### Application Health
```bash
# Check ECS service status
aws ecs describe-services \
  --cluster mtc-ecs-cluster \
  --services ui-service api-service

# Check task health
aws ecs list-tasks --cluster mtc-ecs-cluster
aws ecs describe-tasks --cluster mtc-ecs-cluster --tasks <task-arn>
```

#### Infrastructure Health
```bash
# ALB target health
aws elbv2 describe-target-health --target-group-arn <target-group-arn>

# VPC connectivity
aws ec2 describe-vpcs --filters "Name=tag:Name,Values=mtc-ecs"
```

### Log Management

#### CloudWatch Logs
```bash
# View log groups
aws logs describe-log-groups --log-group-name-prefix "/aws/ecs"

# Stream logs
aws logs tail /aws/ecs/mtc-ecs --follow
```

#### Application Logs
```bash
# Get task ARN
TASK_ARN=$(aws ecs list-tasks --cluster mtc-ecs-cluster --query 'taskArns[0]' --output text)

# View task logs
aws ecs describe-tasks --cluster mtc-ecs-cluster --tasks $TASK_ARN
```

### Backup and Recovery

#### State File Backup
```bash
# Download current state
terraform state pull > backup-$(date +%Y%m%d).tfstate

# Restore from backup (if needed)
terraform state push backup-20240101.tfstate
```

#### Resource Recreation
```bash
# Taint resource for recreation
terraform taint module.app.aws_ecs_service.this

# Replace specific resource
terraform apply -replace=module.app.aws_ecs_service.this
```

## Troubleshooting

### Common Deployment Issues

#### Docker Build Failures
```bash
# Build locally to test
cd modules/app/apps/api
docker build -t test-api .

# Check build logs
docker build --no-cache -t test-api .
```

#### ECR Authentication Issues
```bash
# Manual ECR login
aws ecr get-login-password --region us-east-1 | \
  docker login --username AWS --password-stdin <account>.dkr.ecr.us-east-1.amazonaws.com
```

#### ECS Task Failures
```bash
# Check service events
aws ecs describe-services --cluster mtc-ecs-cluster --services api-service

# View stopped tasks
aws ecs list-tasks --cluster mtc-ecs-cluster --desired-status STOPPED
aws ecs describe-tasks --cluster mtc-ecs-cluster --tasks <stopped-task-arn>
```

#### Network Connectivity Issues
```bash
# Test security group rules
aws ec2 describe-security-groups --group-ids <sg-id>

# Check subnet routing
aws ec2 describe-route-tables --filters "Name=vpc-id,Values=<vpc-id>"
```

### Recovery Procedures

#### Service Recovery
```bash
# Force new deployment
aws ecs update-service \
  --cluster mtc-ecs-cluster \
  --service api-service \
  --force-new-deployment
```

#### Complete Infrastructure Recovery
```bash
# Destroy and recreate (data loss warning)
terraform destroy
terraform apply
```

#### Partial Recovery
```bash
# Import existing resources
terraform import module.infra.aws_vpc.this vpc-12345678
terraform import module.infra.aws_ecs_cluster.this mtc-ecs-cluster
```

## Security Considerations

### Secrets Rotation
```bash
# Update secret in AWS
aws secretsmanager update-secret \
  --secret-id openai_api_key_2 \
  --secret-string "new-api-key-value"

# Force ECS service update
aws ecs update-service \
  --cluster mtc-ecs-cluster \
  --service api-service \
  --force-new-deployment
```

### Access Control
- Use IAM roles instead of access keys where possible
- Implement least-privilege access policies
- Regular access review and cleanup
- Enable CloudTrail for audit logging

### Network Security
- Restrict security group rules to necessary ports/protocols
- Use private subnets for sensitive components
- Implement VPC Flow Logs for network monitoring
- Consider AWS WAF for additional protection

## Best Practices

### Development Workflow
1. Make changes in development environment first
2. Test thoroughly before promoting to production
3. Use version control for all configuration changes
4. Document all changes and deployment procedures

### Resource Naming
- Use consistent naming conventions
- Include environment in resource names
- Use tags for resource organization and cost tracking

### Cost Optimization
- Right-size ECS tasks (CPU/memory)
- Use Fargate Spot for non-critical workloads
- Implement auto-scaling policies
- Regular cost analysis and optimization

### Disaster Recovery
- Regular state file backups
- Cross-region resource replication planning
- Documentation of recovery procedures
- Testing recovery procedures regularly
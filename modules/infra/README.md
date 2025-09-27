# Infrastructure Module

This module creates the core AWS infrastructure components needed to run containerized applications on ECS Fargate.

## Overview

The infrastructure module provisions:
- VPC with public subnets across multiple AZs
- Application Load Balancer with listeners
- ECS Cluster for running containers
- Security Groups for network access control
- IAM roles and policies for ECS execution
- Internet Gateway and routing tables

## Architecture Diagram

```
Internet Gateway
       |
   Route Table
       |
Public Subnets (Multi-AZ)
       |
Application Load Balancer
       |
Security Groups
       |
ECS Cluster (Fargate)
```

## Resources Created

### Networking
- **VPC**: Isolated network environment
- **Internet Gateway**: Provides internet access
- **Public Subnets**: Distributed across availability zones
- **Route Tables**: Direct traffic to internet gateway

### Load Balancing
- **Application Load Balancer**: Layer 7 load balancer
- **ALB Listener**: HTTP listener on port 80
- **Security Group**: Controls access to ALB

### Container Platform
- **ECS Cluster**: Container orchestration platform
- **Security Group**: Controls access to ECS tasks

### Identity and Access
- **ECS Execution Role**: Allows ECS to manage tasks
- **IAM Policies**: Permissions for ECR and Secrets Manager

## Variables

| Name | Type | Description | Default |
|------|------|-------------|---------|
| `vpc_cidr` | `string` | CIDR block for VPC | Required |
| `num_subnets` | `number` | Number of public subnets to create | Required |
| `allowed_ips` | `set(string)` | IP addresses allowed to access ALB | Required |

## Outputs

| Name | Description |
|------|-------------|
| `execution_role_arn` | ARN of ECS execution role |
| `subnets` | List of subnet IDs |
| `app_security_group_id` | Security group ID for applications |
| `cluster_arn` | ECS cluster ARN |
| `vpc_id` | VPC ID |
| `alb_listener_arn` | ALB listener ARN |
| `alb_dns_name` | ALB DNS name for external access |

## Security Groups

### ALB Security Group (`alb_sg`)
- **Inbound**: HTTP (80) from allowed IP ranges
- **Outbound**: All traffic to application security group

### Application Security Group (`app_sg`)
- **Inbound**: All traffic from ALB security group
- **Outbound**: All traffic to internet (0.0.0.0/0)

## Usage Example

```hcl
module "infra" {
  source      = "./modules/infra"
  vpc_cidr    = "10.0.0.0/16"
  num_subnets = 3
  allowed_ips = ["0.0.0.0/0"]  # Allow from anywhere
}

# Access outputs
output "cluster_arn" {
  value = module.infra.cluster_arn
}
```

## Network Configuration

The module creates a public subnet in each available AZ up to the specified `num_subnets`:

```hcl
# Example with 3 subnets in different AZs
# Subnet 1: 10.0.0.0/24 in us-east-1a
# Subnet 2: 10.0.1.0/24 in us-east-1b  
# Subnet 3: 10.0.2.0/24 in us-east-1c
```

## IAM Permissions

The ECS execution role includes:
- `AmazonECSTaskExecutionRolePolicy` (managed policy)
- Custom policy for Secrets Manager access:
  ```json
  {
    "Version": "2012-10-17",
    "Statement": [
      {
        "Action": ["secretsmanager:GetSecretValue"],
        "Effect": "Allow",
        "Resource": "*"
      }
    ]
  }
  ```

## Best Practices

1. **Security Groups**: Use principle of least privilege
2. **Subnets**: Distribute across multiple AZs for high availability
3. **CIDR Planning**: Choose non-overlapping CIDR blocks
4. **Resource Naming**: Consistent naming convention with "mtc-ecs" prefix

## Troubleshooting

### Common Issues

1. **Insufficient AZs**: Reduce `num_subnets` if region has fewer AZs
2. **CIDR Conflicts**: Ensure VPC CIDR doesn't overlap with existing networks
3. **Security Group Rules**: Verify correct inbound/outbound rules for connectivity

### Debugging Commands

```bash
# List subnets
aws ec2 describe-subnets --filters "Name=vpc-id,Values=<vpc-id>"

# Check security group rules
aws ec2 describe-security-groups --group-ids <sg-id>

# View ECS cluster
aws ecs describe-clusters --clusters mtc-ecs-cluster
```
# Architecture Documentation

This document provides a comprehensive overview of the Terraform Quiz application architecture deployed on AWS ECS.

## High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                           Internet                              │
└─────────────────────┬───────────────────────────────────────────┘
                      │
                      ▼
┌─────────────────────────────────────────────────────────────────┐
│                  Application Load Balancer                     │
│                     (Port 80)                                  │
│  ┌─────────────────┐              ┌─────────────────┐          │
│  │   ALB Listener  │              │  Security Group │          │
│  │   Rules         │              │   (alb_sg)      │          │
│  └─────────────────┘              └─────────────────┘          │
└─────────────────────┬───────────────────────────────────────────┘
                      │
          ┌───────────┴───────────┐
          │                       │
          ▼                       ▼
┌─────────────────┐      ┌─────────────────┐
│   UI Service    │      │  API Service    │
│   (Port 80)     │      │  (Port 5000)    │
│   Path: /*      │      │  Path: /api/*   │
│   Priority: 20  │      │  Priority: 10   │
└─────────────────┘      └─────────────────┘
          │                       │
          ▼                       ▼
┌─────────────────────────────────────────────────────────────────┐
│                       ECS Cluster                              │
│  ┌─────────────────────────────────────────────────────────────┤
│  │                    Fargate Tasks                            │
│  │  ┌─────────────────┐      ┌─────────────────┐              │
│  │  │   UI Container  │      │  API Container  │              │
│  │  │   (Nginx)       │      │   (Flask)       │              │
│  │  │   256 CPU       │      │   256 CPU       │              │
│  │  │   512 MB RAM    │      │   512 MB RAM    │              │
│  │  └─────────────────┘      └─────────────────┘              │
│  └─────────────────────────────────────────────────────────────┤
│                                                                 │
│  Security Group: app_sg                                         │
│  Network Mode: awsvpc                                           │
└─────────────────────────────────────────────────────────────────┘
                      │
                      ▼
┌─────────────────────────────────────────────────────────────────┐
│                    VPC Network                                  │
│  ┌─────────────────────────────────────────────────────────────┤
│  │            Public Subnets (Multi-AZ)                       │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐         │
│  │  │   Subnet    │  │   Subnet    │  │   Subnet    │         │
│  │  │ us-east-1a  │  │ us-east-1b  │  │ us-east-1c  │         │
│  │  │10.0.0.0/24  │  │10.0.1.0/24  │  │10.0.2.0/24  │         │
│  │  └─────────────┘  └─────────────┘  └─────────────┘         │
│  └─────────────────────────────────────────────────────────────┤
│                                                                 │
│  Internet Gateway → Route Tables → Subnets                     │
└─────────────────────────────────────────────────────────────────┘
                      │
                      ▼
┌─────────────────────────────────────────────────────────────────┐
│                 Supporting Services                             │
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐  │
│  │       ECR       │  │ Secrets Manager │  │  CloudWatch     │  │
│  │   Repositories  │  │  OpenAI API Key │  │     Logs        │  │
│  │   ui:latest     │  │                 │  │                 │  │
│  │   api:latest    │  │                 │  │                 │  │
│  └─────────────────┘  └─────────────────┘  └─────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
```

## Component Architecture

### 1. Load Balancer Layer

**Application Load Balancer (ALB)**
- **Purpose**: Entry point for all traffic, SSL termination, path-based routing
- **Configuration**: 
  - Public-facing (internet-facing)
  - HTTP listener on port 80
  - Default action: 503 error page

**Listener Rules**
- **API Service**: Priority 10, Path `/api/*` → API target group
- **UI Service**: Priority 20, Path `/*` → UI target group

### 2. Application Layer

#### UI Service (Frontend)
```yaml
Technology: React + Nginx
Port: 80
Resources: 256 CPU, 512 MB RAM
Health Check: GET /*
Scaling: 1 instance (configurable)
Container Image: nginx:latest + static files
```

**Features:**
- Terraform quiz interface
- Real-time question fetching
- Answer submission form
- AI feedback display
- Responsive design with Tailwind CSS

#### API Service (Backend)
```yaml
Technology: Flask + OpenAI
Port: 5000
Resources: 256 CPU, 512 MB RAM
Health Check: GET /api/healthcheck
Scaling: 1 instance (configurable)
Container Image: python:3.9-slim-buster + Flask app
```

**API Endpoints:**
- `GET /api/question` - Generate Terraform questions using OpenAI
- `POST /api/submit` - Submit answers and get AI feedback
- `GET /api/healthcheck` - Service health status

### 3. Container Platform

**ECS Fargate**
- **Cluster**: `mtc-ecs-cluster`
- **Launch Type**: Fargate (serverless containers)
- **Network Mode**: awsvpc (dedicated ENI per task)
- **Service Discovery**: ALB target groups

**Task Definitions:**
```hcl
# UI Task
Family: ui-task
CPU: 256 vCPU
Memory: 512 MB
Network: awsvpc
Execution Role: ecsExecutionRole

# API Task  
Family: api-task
CPU: 256 vCPU
Memory: 512 MB
Network: awsvpc
Execution Role: ecsExecutionRole
Secrets: OpenAI API Key from Secrets Manager
```

### 4. Network Architecture

**VPC Configuration**
```yaml
CIDR: 10.0.0.0/16
Public Subnets: 
  - 10.0.0.0/24 (us-east-1a)
  - 10.0.1.0/24 (us-east-1b) 
  - 10.0.2.0/24 (us-east-1c)
Internet Gateway: Attached
Route Tables: Public routing (0.0.0.0/0 → IGW)
```

**Security Groups**
```yaml
ALB Security Group (alb_sg):
  Inbound: HTTP/80 from 0.0.0.0/0
  Outbound: All traffic to app_sg

App Security Group (app_sg):
  Inbound: All traffic from alb_sg
  Outbound: All traffic to 0.0.0.0/0
```

### 5. Container Registry

**Amazon ECR**
- **Repositories**: `ui`, `api`
- **Image Tags**: Version-specific + latest
- **Authentication**: IAM-based
- **Lifecycle**: Force delete enabled

## Data Flow

### 1. User Request Flow
```
User Browser → ALB → ECS Service → Container → Response
```

#### UI Request (`GET /`)
1. User requests `http://alb-dns-name/`
2. ALB routes to UI service (priority 20, path `/*`)
3. Nginx serves `index.html` and `script.js`
4. Browser loads Terraform quiz interface

#### API Request (`GET /api/question`)
1. Frontend calls `http://alb-dns-name/api/question`
2. ALB routes to API service (priority 10, path `/api/*`)
3. Flask app calls OpenAI API for question generation
4. JSON response with Terraform question returned

#### Answer Submission (`POST /api/submit`)
1. User submits answer via frontend
2. Frontend posts to `http://alb-dns-name/api/submit`
3. ALB routes to API service
4. Flask app calls OpenAI API for feedback
5. JSON response with AI feedback returned

### 2. Container Deployment Flow
```
Source Code → Docker Build → ECR Push → ECS Deploy → ALB Registration
```

1. **Build Phase**: Terraform builds Docker images locally
2. **Push Phase**: Images tagged and pushed to ECR
3. **Deploy Phase**: ECS pulls images and starts tasks
4. **Registration**: Healthy tasks register with ALB target groups

### 3. Traffic Routing

**Path-Based Routing Logic**
```
Request Path → Evaluation → Target

/api/question → Matches /api/* → API Service
/api/submit → Matches /api/* → API Service  
/api/healthcheck → Matches /api/* → API Service
/ → Matches /* (lower priority) → UI Service
/static/style.css → Matches /* → UI Service
/any-other-path → Matches /* → UI Service
```

## Security Architecture

### 1. Network Security

**Multi-Layer Security Model**
```
Internet → WAF (optional) → ALB → Security Groups → ECS Tasks
```

**Security Group Rules**
- Principle of least privilege
- Layered security (ALB → App)
- No direct internet access to containers

### 2. Identity and Access Management

**ECS Execution Role**
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {"Service": "ecs-tasks.amazonaws.com"},
      "Action": "sts:AssumeRole"
    }
  ]
}
```

**Attached Policies**
- `AmazonECSTaskExecutionRolePolicy` (AWS managed)
- Custom Secrets Manager policy

### 3. Secrets Management

**AWS Secrets Manager Integration**
```yaml
Secret: openai_api_key_2
Encryption: AWS KMS
Access: ECS execution role only
Rotation: Manual (configurable for automatic)
```

**Container Secret Injection**
```hcl
secrets = [
  {
    name      = "OPENAI_API_KEY"
    valueFrom = "arn:aws:secretsmanager:region:account:secret:openai_api_key_2"
  }
]
```

## Scalability Architecture

### 1. Horizontal Scaling

**ECS Service Scaling**
```yaml
Current: 1 task per service
Maximum: Configurable (limited by subnet capacity)
Auto Scaling: Can be configured with CloudWatch metrics
Target Tracking: CPU/Memory utilization
```

**ALB Scaling**
- Automatic scaling built into ALB
- No manual intervention required
- Handles traffic distribution automatically

### 2. Vertical Scaling

**Task Resource Scaling**
```yaml
Current: 256 CPU, 512 MB per task
Options: 
  - 512 CPU, 1024 MB
  - 1024 CPU, 2048 MB
  - 2048 CPU, 4096 MB
  - 4096 CPU, up to 30 GB
```

### 3. Geographic Scaling

**Multi-Region Deployment**
- Deploy infrastructure in multiple AWS regions
- Use Route 53 for DNS-based load balancing
- Cross-region ECR replication for images

## Monitoring and Observability

### 1. Health Monitoring

**Application Health Checks**
```yaml
UI Service: HTTP GET /*
API Service: HTTP GET /api/healthcheck
Frequency: 30 seconds
Timeout: 5 seconds
Healthy Threshold: 2 consecutive successes
Unhealthy Threshold: 2 consecutive failures
```

**Infrastructure Health**
- ECS service health monitoring
- ALB target group health
- CloudWatch container insights

### 2. Logging Architecture

**Log Flow**
```
Container Logs → CloudWatch Logs → Analysis/Alerting
```

**Log Groups**
- `/aws/ecs/ui-service`
- `/aws/ecs/api-service`

### 3. Metrics and Alerting

**Key Metrics**
- Request count and latency
- Container CPU and memory utilization
- Task start/stop events
- Health check status

## Disaster Recovery

### 1. High Availability

**Multi-AZ Deployment**
- Subnets span multiple availability zones
- ECS tasks distributed across AZs
- ALB automatically handles AZ failures

### 2. Backup Strategy

**State Management**
- Terraform state stored in S3
- State file versioning enabled
- Cross-region state replication recommended

**Container Images**
- ECR repositories with lifecycle policies
- Image versioning and tagging
- Cross-region replication available

### 3. Recovery Procedures

**Service Recovery**
- ECS automatic task replacement
- ALB automatic traffic rerouting
- CloudWatch alarms for proactive monitoring

**Infrastructure Recovery**
- Terraform state-based recovery
- Infrastructure as Code for consistency
- Documented runbooks for procedures

## Performance Characteristics

### 1. Current Performance Profile

```yaml
UI Service:
  Response Time: <100ms (static content)
  Throughput: ~1000 req/sec per task
  
API Service:
  Response Time: 2-5 seconds (depends on OpenAI API)
  Throughput: ~50 req/sec per task (limited by OpenAI rate limits)

Infrastructure:
  Cold Start: 30-60 seconds (Fargate task startup)
  Warm Start: <1 second (existing healthy tasks)
```

### 2. Bottlenecks and Constraints

**Current Limitations**
- Single task per service (no redundancy)
- OpenAI API rate limits and latency
- No caching layer for questions/responses
- No CDN for static assets

**Scaling Bottlenecks**
- OpenAI API quotas
- Subnet IP address capacity
- ECS service limits per cluster

### 3. Optimization Opportunities

**Performance Improvements**
- Implement Redis cache for questions
- Add CloudFront CDN for UI assets
- Use API Gateway for rate limiting
- Implement connection pooling

**Cost Optimizations**
- Use Fargate Spot for development
- Implement auto-scaling policies
- Optimize container resource allocation
- Use reserved capacity for predictable workloads

## Evolution and Roadmap

### 1. Short-term Improvements

- Add health monitoring and alerting
- Implement auto-scaling policies
- Add SSL/TLS termination
- Improve error handling and logging

### 2. Medium-term Enhancements

- Multi-region deployment
- CI/CD pipeline integration
- Database integration for question storage
- User authentication and sessions

### 3. Long-term Vision

- Microservices decomposition
- Event-driven architecture
- Machine learning integration
- Advanced analytics and reporting
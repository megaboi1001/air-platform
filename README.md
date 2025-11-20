# AIR Studio All-in-One Terraform Deployment

This directory contains a refactored version of the AIR Studio infrastructure that deploys all components in a single Terraform run.

## Structure

```
all-in-one/
├── main.tf              # Root module orchestrating all submodules
├── variables.tf         # All input variables
├── outputs.tf           # All outputs
├── versions.tf          # Provider and backend configuration
├── terraform.tfvars     # Variable values
├── backend.tfvars       # S3 backend configuration
└── modules/
    ├── network/         # VPC, subnets, security groups
    ├── bastion/         # Bastion host
    ├── eks/             # EKS cluster and node groups
    ├── eks_resources/   # ALB controller, storage classes
    └── database/        # RDS MySQL and OpenSearch
```

## Prerequisites

Same as the original deployment:
- terraform >= 1.5.4
- aws cli >= 2.27 (with credentials configured)
- kubectl >= 1.32
- helm

## Pre-deployment Setup

### 1. Create Required AWS Resources
```bash
# Create S3 bucket for Terraform state
aws s3 mb s3://tfstate-bucket-air --region us-east-1

# Create EC2 Key Pair
aws ec2 create-key-pair --key-name air-platform-key --region us-east-1

# Create OpenSearch service-linked role (if needed)
aws iam create-service-linked-role --aws-service-name opensearchservice.amazonaws.com
```

### 2. Configure Variables
Edit `terraform.tfvars` with your specific values:
- region, azs, vpc_cidr
- pem_key_name
- company_ips_for_sg
- database credentials (db_password, os_master_user_password)
- platform_domain

Edit `backend.tfvars` with your S3 bucket name.

## Deployment

### Single Command Deployment

```bash
cd all-in-one

# Initialize Terraform
terraform init -backend-config=backend.tfvars

# Review the plan
terraform plan -var-file=terraform.tfvars

# Apply all infrastructure
terraform apply -var-file=terraform.tfvars
```

## What Gets Deployed

1. **Network Module**: VPC, subnets, security groups, NAT gateway
2. **Bastion Module**: EC2 bastion host with SSM access
3. **EKS Module**: EKS cluster, node groups, EFS, ECR repositories
4. **EKS Resources Module**: ALB controller, storage classes
5. **Database Module**: RDS MySQL and OpenSearch

## Outputs

After deployment, you'll see:
- VPC and subnet IDs
- EKS cluster name and endpoint
- EFS ID
- RDS endpoint
- OpenSearch endpoint
- Bastion public IP

## Next Steps

After infrastructure deployment, continue with:
1. Database initialization (see `2_db/db-init-config.sh`)
2. Container image setup (see `image_pull_push.py`)
3. Kubernetes secrets (see `create-k8s-ns-and-secret.sh`)
4. Application deployment (see `3_helm-chart/`)

## Cleanup

```bash
terraform destroy -var-file=terraform.tfvars -auto-approve
```
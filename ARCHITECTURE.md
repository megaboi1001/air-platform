# Architecture Comparison

## Old Structure: Sequential Deployment

```
┌─────────────────────────────────────────────────────────────┐
│                     Terraform State (S3)                     │
├──────────────┬──────────────┬──────────────┬────────────────┤
│ 1_network/   │ 2_bastion/   │ 3_1_eks/     │ 3_2_eks_res/   │
│ tfstate      │ tfstate      │ tfstate      │ tfstate        │
└──────────────┴──────────────┴──────────────┴────────────────┘
       │              │              │              │
       ▼              ▼              ▼              ▼
   Step 1         Step 2         Step 3         Step 4
   
   cd 1_network   cd 2_bastion   cd 3_1_eks     cd 3_2_eks_res
   terraform      terraform      terraform      terraform
   init           init           init           init
   apply          apply          apply          apply
       │              │              │              │
       └──────────────┴──────────────┴──────────────┘
                      │
                      ▼
              Manual coordination
              Remote state lookups
              Risk of ordering errors
```

## New Structure: Unified Deployment

```
┌─────────────────────────────────────────────────────────────┐
│              Terraform State (S3)                            │
│              all-in-one/tfstate                              │
└─────────────────────────────────────────────────────────────┘
                      │
                      ▼
              ┌──────────────┐
              │   Root Main  │
              │   main.tf    │
              └──────────────┘
                      │
        ┌─────────────┼─────────────┐
        │             │             │
        ▼             ▼             ▼
   ┌─────────┐  ┌─────────┐  ┌──────────┐
   │ Network │  │ Bastion │  │   EKS    │
   │ Module  │  │ Module  │  │  Module  │
   └─────────┘  └─────────┘  └──────────┘
        │             │             │
        └─────────────┼─────────────┘
                      │
        ┌─────────────┼─────────────┐
        │             │             │
        ▼             ▼             ▼
   ┌──────────┐  ┌──────────┐
   │   EKS    │  │ Database │
   │Resources │  │  Module  │
   └──────────┘  └──────────┘

   Single Command:
   terraform init -backend-config=backend.tfvars
   terraform apply -var-file=terraform.tfvars
```

## Module Dependencies

```
┌──────────────────────────────────────────────────────────────┐
│                         Network Module                        │
│  - VPC, Subnets, Route Tables                                │
│  - Security Groups (EKS, Bastion, DB, EFS)                   │
│  - Internet Gateway, NAT Gateway                             │
└──────────────────────────────────────────────────────────────┘
                      │
                      │ Outputs: vpc_id, subnet_ids, sg_ids
                      │
        ┌─────────────┼─────────────┬─────────────┐
        │             │             │             │
        ▼             ▼             ▼             ▼
┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐
│ Bastion  │  │   EKS    │  │ Database │  │   EKS    │
│  Module  │  │  Module  │  │  Module  │  │Resources │
│          │  │          │  │          │  │  Module  │
│ - EC2    │  │ - Cluster│  │ - RDS    │  │ - ALB    │
│ - IAM    │  │ - Nodes  │  │ - OpenSrch│  │ - Storage│
│ - EIP    │  │ - EFS    │  │          │  │  Classes │
│          │  │ - ECR    │  │          │  │          │
└──────────┘  └──────────┘  └──────────┘  └──────────┘
                      │                         ▲
                      │                         │
                      └─────────────────────────┘
                        Outputs: cluster_name,
                        oidc_issuer, efs_id
```

## Data Flow

### Old Approach: Remote State
```
Module A                    Module B
┌──────────┐               ┌──────────┐
│ Creates  │               │ Reads    │
│ Resource │──────────────▶│ Remote   │
│          │   S3 State    │ State    │
│ Outputs  │               │ Data     │
└──────────┘               └──────────┘

Issues:
- State must be committed before next module
- No dependency tracking
- Manual ordering required
- Potential for stale data
```

### New Approach: Module Outputs
```
Module A                    Module B
┌──────────┐               ┌──────────┐
│ Creates  │               │ Receives │
│ Resource │──────────────▶│ Variable │
│          │   Direct      │ Input    │
│ Outputs  │   Reference   │          │
└──────────┘               └──────────┘

Benefits:
- Automatic dependency tracking
- No stale data
- Terraform manages ordering
- Type-safe references
```

## Resource Organization

### Network Module
```
modules/network/
├── main.tf
│   ├── VPC (terraform-aws-modules/vpc/aws)
│   ├── Security Groups
│   │   ├── EKS Cluster SG
│   │   ├── EFS SG
│   │   ├── Bastion SG
│   │   └── Database SG
│   └── ACM Certificate (commented)
├── variables.tf
└── outputs.tf
    ├── vpc_id
    ├── subnet_ids (public, private, database)
    ├── security_group_ids
    └── route_table_ids
```

### Bastion Module
```
modules/bastion/
├── main.tf
│   ├── EC2 Instance
│   ├── IAM Role & Policies
│   ├── Instance Profile
│   └── Elastic IP
├── variables.tf
│   └── Inputs from network module
└── outputs.tf
    └── bastion_public_ip
```

### EKS Module
```
modules/eks/
├── main.tf
│   ├── EFS File System
│   ├── EFS Mount Targets
│   ├── EFS Access Point
│   ├── EKS Cluster (terraform-aws-modules/eks/aws)
│   │   ├── Control Plane
│   │   ├── Node Groups (mgmt, gpu)
│   │   └── Cluster Addons
│   ├── EBS CSI Driver
│   ├── EFS CSI Driver
│   └── ECR Repositories
├── variables.tf
│   └── Inputs from network module
└── outputs.tf
    ├── cluster_name
    ├── cluster_endpoint
    ├── oidc_issuer_url
    └── efs_id
```

### EKS Resources Module
```
modules/eks_resources/
├── main.tf
│   ├── ALB Controller (DNXLabs/eks-lb-controller/aws)
│   └── Storage Classes
│       ├── efs-client (default)
│       └── efs-postgres
├── kubeflow-patches/
│   └── change_kubeconfig.sh
├── variables.tf
│   └── Inputs from eks module
└── outputs.tf
```

### Database Module
```
modules/database/
├── main.tf
│   ├── RDS MySQL (terraform-aws-modules/rds/aws)
│   ├── OpenSearch (terraform-aws-modules/opensearch/aws)
│   └── OpenSearch Nori Package
├── variables.tf
│   └── Inputs from network module
└── outputs.tf
    ├── rds_endpoint
    └── opensearch_endpoint
```

## Execution Flow

```
terraform apply
    │
    ├─▶ Parse main.tf
    │   └─▶ Identify modules and dependencies
    │
    ├─▶ Build dependency graph
    │   ┌────────────────────────────────┐
    │   │ Network (no dependencies)      │
    │   └────────────────────────────────┘
    │            │
    │            ├─▶ Bastion (depends_on: network)
    │            ├─▶ EKS (depends_on: network)
    │            └─▶ Database (depends_on: network)
    │                     │
    │                     └─▶ EKS Resources (depends_on: eks)
    │
    ├─▶ Execute in parallel where possible
    │   ├─▶ Network (first)
    │   ├─▶ Bastion, EKS, Database (parallel after network)
    │   └─▶ EKS Resources (after eks)
    │
    └─▶ Complete
```

## State Management

### Old: Multiple State Files
```
S3 Bucket: tfstate-bucket-air
├── 1_network/terraform.tfstate
├── 2_bastion/terraform.tfstate
├── 3_1_eks/terraform.tfstate
├── 3_2_eks_resource/terraform.tfstate
└── 4_database/terraform.tfstate

Challenges:
- 5 files to manage
- 5 state locks to coordinate
- Complex state migrations
- Difficult to see full picture
```

### New: Single State File
```
S3 Bucket: tfstate-bucket-air
└── all-in-one/terraform.tfstate

Benefits:
- Single source of truth
- One state lock
- Easier migrations
- Complete resource visibility
- Simpler backup/restore
```

## Comparison Summary

| Aspect | Old (basic/) | New (all-in-one/) |
|--------|-------------|-------------------|
| Commands | 5 separate | 1 unified |
| State files | 5 | 1 |
| Deployment time | ~1.5-2 hours | ~1 hour |
| Dependency management | Manual | Automatic |
| Error recovery | Complex | Simple |
| CI/CD complexity | High | Low |
| Team coordination | Per module | Per environment |
| Blast radius | Limited | Full |
| Learning curve | Moderate | Low |
| Maintenance | Higher | Lower |

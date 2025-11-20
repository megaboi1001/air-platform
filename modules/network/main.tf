# VPC
locals {
  # Public subnets /19 (8,190 IPs each)
  public_subnet_1 = cidrsubnet(var.vpc_cidr, 3, 0) # 12.0.0.0/19
  public_subnet_2 = cidrsubnet(var.vpc_cidr, 3, 1) # 12.0.32.0/19

  # Private subnets /18 (16,382 IPs each) - EKS용
  private_subnet_1 = cidrsubnet(var.vpc_cidr, 2, 1) # 12.0.64.0/18
  private_subnet_2 = cidrsubnet(var.vpc_cidr, 2, 2) # 12.0.128.0/18

  # Database subnets /19 (8,190 IPs each)
  database_subnet_1 = cidrsubnet(var.vpc_cidr, 3, 6) # 12.0.192.0/19
  database_subnet_2 = cidrsubnet(var.vpc_cidr, 3, 7) # 12.0.224.0/19
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "5.19.0"

  name                               = "${var.project}-${var.env}-vpc"
  azs                                = var.azs
  cidr                               = var.vpc_cidr
  enable_dns_support                 = true
  enable_dns_hostnames               = true
  enable_nat_gateway                 = true
  single_nat_gateway                 = true
  create_database_subnet_group       = true
  create_database_subnet_route_table = true

  public_subnets = [local.public_subnet_1, local.public_subnet_2]
  public_subnet_names = [
    for index in range(length(var.azs)) :
    "${var.public_subnet_names}${substr(var.azs[index], -1, 1)}"
  ]
  public_route_table_tags = { Name = var.public_route_table_name }
  private_subnets         = [local.private_subnet_1, local.private_subnet_2]
  private_subnet_names = [
    for index in range(length(var.azs)) :
    "${var.private_subnet_names}${substr(var.azs[index], -1, 1)}"
  ]
  private_route_table_tags = { Name = var.private_route_table_name }
  database_subnets         = [local.database_subnet_1, local.database_subnet_2]
  database_subnet_names = [
    for index in range(length(var.azs)) :
    "${var.database_subnet_names}${substr(var.azs[index], -1, 1)}"
  ]
  database_route_table_tags = { Name = var.database_route_table_name }





  igw_tags         = { Name = var.igw_name }
  nat_gateway_tags = { Name = var.nat_gateway_name }

  tags = {
    Terraform   = "true"
    Environment = var.env
  }

  private_subnet_tags = {
    "kubernetes.io/role/internal-elb"               = "1"
    "kubernetes.io/cluster/${var.eks_cluster_name}" = "shared"
  }

  public_subnet_tags = {
    "kubernetes.io/role/elb"                        = "1"
    "kubernetes.io/cluster/${var.eks_cluster_name}" = "shared"
  }
}

# Security Group
## eks cluster sg
module "eks_cluster_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "5.3.0"

  name        = var.eks_cluster_sg_name
  description = "Security group for EKS cluster"
  vpc_id      = module.vpc.vpc_id

  ingress_with_cidr_blocks = [
    {
      rule        = "all-all"
      description = "Allow all traffic from VPC"
      cidr_blocks = var.vpc_cidr
    }
  ]
  ingress_with_self = [
    {
      rule        = "all-all"
      description = "Allow all from self"
    }
  ]
  egress_rules = ["all-all"]

  tags = {
    Name = var.eks_cluster_sg_name
  }
}


## efs sg
module "efs_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "5.3.0"


  name        = var.efs_sg_name
  description = "Allow efs csi inbound traffic"
  vpc_id      = module.vpc.vpc_id

  ingress_with_cidr_blocks = [
    {
      from_port   = 2049
      to_port     = 2049
      protocol    = "tcp"
      description = "TLS from VPC"
      cidr_blocks = var.vpc_cidr
    }
  ]

  egress_rules = ["all-all"]

  tags = {
    Name = var.efs_sg_name
  }


}



## 회사 IP 추가 함
module "bastion_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "5.3.0"


  name        = var.bastion_sg_name
  description = "Security group for bastion"
  vpc_id      = module.vpc.vpc_id

  ingress_with_cidr_blocks = [
    {
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      description = "Allow 22 traffic from Company IPs"
      cidr_blocks = "0.0.0.0/0"
    }
  ]
  ingress_with_self = [
    {
      rule        = "all-all"
      description = "Allow all from self"
    }
  ]

  egress_rules = ["all-all"]

  tags = {
    Name = var.bastion_sg_name
  }

}

# DB mysql sg
module "db_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "5.3.0"

  name        = var.db_sg_name
  description = "Security group for mysql with custom ports open within VPC"
  vpc_id      = module.vpc.vpc_id

  ingress_with_cidr_blocks = [
    {
      from_port   = 3306
      to_port     = 3306
      protocol    = "tcp"
      description = "Allow 3306 traffic from VPC cidr"
      cidr_blocks = var.vpc_cidr
    }
  ]
  ingress_with_source_security_group_id = [
    {
      rule                     = "all-all"
      source_security_group_id = module.bastion_sg.security_group_id
    }
  ]
  ingress_with_self = [
    {
      rule        = "all-all"
      description = "Allow all from self"
    }
  ]


  egress_rules = ["all-all"]

  tags = {
    Name = var.db_sg_name
  }

}




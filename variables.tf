variable "region" {
  default = "us-east-1"
}

variable "profile" {
  default = ""
  type    = string
}

variable "azs" {
  description = "A list of availability zones names or ids in the region"
  default     = []
  type        = list(string)
}

variable "vpc_cidr" {
  description = "VPC CIDR Range"
  type        = string
  default     = "10.0.0.0/16"
}

variable "project" {
  description = "The Name of this project"
  type        = string
  default     = ""
}

variable "env" {
  description = "Environment"
  type        = string
  default     = "dev"
}

variable "company_ips_for_sg" {
  description = ""
  type        = list(string)
  default     = []
}



# Network variables
variable "public_subnet_names" {
  type = string
}

variable "private_subnet_names" {
  type = string
}

variable "database_subnet_names" {
  type = string
}

variable "public_route_table_name" {
  type = string
}

variable "private_route_table_name" {
  type = string
}

variable "database_route_table_name" {
  type = string
}

variable "igw_name" {
  type = string
}

variable "nat_gateway_name" {
  type = string
}

variable "eks_cluster_sg_name" {
  type = string
}

variable "efs_sg_name" {
  type = string
}

variable "bastion_sg_name" {
  type = string
}

variable "db_sg_name" {
  type = string
}

# Bastion variables
variable "workbench_instance_type" {
  description = ""
  default     = "t2.micro"
  type        = string
}

variable "pem_key_name" {
  description = ""
  default     = ""
  type        = string
}

variable "workbench_iam_role_name" {
  description = ""
  default     = "bastion-ssm-role"
  type        = string
}

variable "create_iam_instance_profile" {
  description = ""
  default     = true
  type        = bool
}

variable "workbench_iam_role_policies" {
  description = ""
  default = {
    ssm = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
  }
  type = map(string)
}

variable "workbench_volume_type" {
  description = ""
  default     = "gp3"
  type        = string
}

variable "workbench_volume_size" {
  description = ""
  default     = 8
  type        = number
}

variable "workbench_instance_count" {
  description = ""
  default     = 1
  type        = number
}

variable "workbench_instance_name" {
  description = ""
  default     = "workbench"
  type        = string
}

variable "workbench_use_ami" {
  description = ""
  default     = false
  type        = bool
}

variable "workbench_instance_ami" {
  description = ""
  default     = ""
  type        = string
}

# EKS variables
variable "cluster_version" {
  description = "Cluster version"
  type        = string
  default     = "dev"
}

variable "nfs_server_path" {
  description = "nfs_server_path"
  type        = string
  default     = "/data"
}

variable "ecr_names" {
  description = ""
  type        = list(string)
  default     = []
}

variable "eks_node_group_iam_role_additional_policies" {
  description = "iam_role_additional_policies"
  default = {
    ssm = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore",
    ecr = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPowerUser"
  }
  type = map(string)
}

variable "scheduler_up_time" {
  description = "scheduler_up_time"
  type        = string
  default     = "0 7 * * 1-5"
}

variable "scheduler_down_time" {
  description = "scheduler_down_time"
  type        = string
  default     = "0 20 * * 1-5"
}

variable "mgmt_node_group_instance_type" {
  description = "mgmt_node_group_instance_type"
  type        = string
  default     = "t3.2xlarge"
}

variable "mgmt_node_group_desired_size" {
  description = "mgmt_node_group_desired_size"
  type        = number
  default     = 5
}

variable "mgmt_node_group_onoff" {
  description = "mgmt_node_group_onoff"
  type        = bool
  default     = true
}

variable "mgmt_node_group_name" {
  description = "mgmt_node_group_name"
  type        = string
  default     = "node-group-platform"
}

variable "gpu_node_group_onoff" {
  description = "gpu_node_group_onoff"
  type        = bool
  default     = true
}

variable "gpu_node_group_name" {
  description = "gpu_node_group_name"
  type        = string
  default     = "node-group-gpu"
}

variable "gpu_node_group_instance_type" {
  description = "gpu_node_group_instance_type"
  type        = string
  default     = "g6.2xlarge"
}

variable "gpu_node_group_desired_size" {
  description = "gpu_node_group_desired_size"
  type        = number
  default     = 0
}

variable "gpu_node_group_ami_type" {
  description = "gpu_node_group_ami_type"
  type        = string
  default     = "AL2023_x86_64_NVIDIA"
}

variable "eks_cluster_name" {
  type    = string
  default = "eks-cluster"
}

variable "efs_name" {
  type    = string
  default = "air-studio-efs"
}

variable "eks_cluster_access_entries" {
  type    = list(string)
  default = []
}

variable "create_eks_access_entry" {
  type    = bool
  default = false
}

# Database variables
variable "rds_mysql_name" {
  type    = string
  default = "air-platform-mysql"
}

variable "db_engine" {
  type    = string
  default = "mysql"
}

variable "db_engine_version" {
  type    = string
  default = "8.0.43"
}

variable "db_instance_class" {
  type    = string
  default = "db.t3.small"
}

variable "db_username" {
  type    = string
  default = "root"
}

variable "db_password" {
  type      = string
  sensitive = true
}

variable "db_port" {
  type    = string
  default = "3306"
}

variable "db_storage_size" {
  type    = string
  default = "20"
}

variable "db_multi_az" {
  type    = bool
  default = false
}

variable "db_availability_zone" {
  type    = string
  default = ""
}

variable "db_use_secret_manager" {
  type    = bool
  default = false
}

variable "db_secret_manager_rotation" {
  type    = bool
  default = false
}

variable "opensearch_name" {
  type    = string
  default = "air-platform-os"
}

variable "os_engine_version" {
  type    = string
  default = "OpenSearch_2.19"
}

variable "os_master_user_name" {
  type    = string
  default = "airstudio"
}

variable "os_master_user_password" {
  type      = string
  sensitive = true
}

variable "os_instance_type" {
  type    = string
  default = "t3.small.search"
}

variable "os_instance_count" {
  type    = number
  default = 1
}

variable "os_zone_awareness_enabled" {
  type    = bool
  default = false
}

variable "os_volume_size" {
  type    = number
  default = 20
}

variable "os_auto_software_update_enabled" {
  type    = bool
  default = false
}

variable "os_nori_package_id" {
  type    = string
  default = ""
}

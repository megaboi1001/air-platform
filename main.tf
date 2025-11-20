# Network Module
module "network" {
  source   = "./modules/network"
  region   = var.region
  profile  = var.profile
  azs      = var.azs
  vpc_cidr = var.vpc_cidr
  project  = var.project
  env      = var.env


  public_subnet_names       = var.public_subnet_names
  private_subnet_names      = var.private_subnet_names
  database_subnet_names     = var.database_subnet_names
  public_route_table_name   = var.public_route_table_name
  private_route_table_name  = var.private_route_table_name
  database_route_table_name = var.database_route_table_name
  igw_name                  = var.igw_name
  nat_gateway_name          = var.nat_gateway_name
  eks_cluster_name          = var.eks_cluster_name
  eks_cluster_sg_name       = var.eks_cluster_sg_name
  efs_sg_name               = var.efs_sg_name
  bastion_sg_name           = var.bastion_sg_name
  db_sg_name                = var.db_sg_name
}

# Bastion Module
module "bastion" {
  source                      = "./modules/bastion"
  depends_on                  = [module.network]
  region                      = var.region
  profile                     = var.profile
  azs                         = var.azs
  project                     = var.project
  env                         = var.env
  workbench_instance_type     = var.workbench_instance_type
  pem_key_name                = var.pem_key_name
  workbench_iam_role_name     = var.workbench_iam_role_name
  create_iam_instance_profile = var.create_iam_instance_profile
  workbench_iam_role_policies = var.workbench_iam_role_policies
  workbench_volume_type       = var.workbench_volume_type
  workbench_volume_size       = var.workbench_volume_size
  workbench_instance_count    = var.workbench_instance_count
  workbench_instance_name     = var.workbench_instance_name
  workbench_use_ami           = var.workbench_use_ami
  workbench_instance_ami      = var.workbench_instance_ami
  eks_cluster_name            = var.eks_cluster_name
  vpc_id                      = module.network.vpc_id
  subnet_id                   = module.network.public_subnet_ids[1]
  bastion_security_group_id   = module.network.bastion_security_group_id
}

# EKS Module
module "eks" {
  source   = "./modules/eks"
  region   = var.region
  profile  = var.profile
  azs      = var.azs
  vpc_cidr = var.vpc_cidr
  project  = var.project
  env      = var.env

  cluster_version                             = var.cluster_version
  nfs_server_path                             = var.nfs_server_path
  pem_key_name                                = var.pem_key_name
  ecr_names                                   = var.ecr_names
  eks_node_group_iam_role_additional_policies = var.eks_node_group_iam_role_additional_policies
  scheduler_up_time                           = var.scheduler_up_time
  scheduler_down_time                         = var.scheduler_down_time
  mgmt_node_group_instance_type               = var.mgmt_node_group_instance_type
  mgmt_node_group_desired_size                = var.mgmt_node_group_desired_size
  mgmt_node_group_onoff                       = var.mgmt_node_group_onoff
  mgmt_node_group_name                        = var.mgmt_node_group_name
  gpu_node_group_onoff                        = var.gpu_node_group_onoff
  gpu_node_group_name                         = var.gpu_node_group_name
  gpu_node_group_instance_type                = var.gpu_node_group_instance_type
  gpu_node_group_desired_size                 = var.gpu_node_group_desired_size
  gpu_node_group_ami_type                     = var.gpu_node_group_ami_type
  eks_cluster_name                            = var.eks_cluster_name
  efs_name                                    = var.efs_name
  eks_cluster_access_entries                  = var.eks_cluster_access_entries
  create_eks_access_entry                     = var.create_eks_access_entry
  vpc_id                                      = module.network.vpc_id
  private_subnet_ids                          = module.network.private_subnet_ids
  eks_cluster_security_group_id               = module.network.eks_cluster_security_group_id
}

# EKS Resources Module
module "eks_resources" {
  source                           = "./modules/eks_resources"
  region                           = var.region
  profile                          = var.profile
  nfs_server_path                  = var.nfs_server_path
  cluster_name                     = module.eks.cluster_name
  cluster_oidc_issuer_url          = module.eks.cluster_oidc_issuer_url
  cluster_identity_oidc_issuer_arn = module.eks.cluster_identity_oidc_issuer_arn
  efs_id                           = module.eks.efs_id
}

# Database Module
module "database" {
  source                          = "./modules/database"
  depends_on                      = [module.network]
  region                          = var.region
  profile                         = var.profile
  azs                             = var.azs
  vpc_cidr                        = var.vpc_cidr
  project                         = var.project
  env                             = var.env
  company_ips_for_sg              = var.company_ips_for_sg
  rds_mysql_name                  = var.rds_mysql_name
  db_engine                       = var.db_engine
  db_engine_version               = var.db_engine_version
  db_instance_class               = var.db_instance_class
  db_username                     = var.db_username
  db_password                     = var.db_password
  db_port                         = var.db_port
  db_storage_size                 = var.db_storage_size
  db_multi_az                     = var.db_multi_az
  db_availability_zone            = var.db_availability_zone
  db_use_secret_manager           = var.db_use_secret_manager
  db_secret_manager_rotation      = var.db_secret_manager_rotation
  opensearch_name                 = var.opensearch_name
  os_engine_version               = var.os_engine_version
  os_master_user_name             = var.os_master_user_name
  os_master_user_password         = var.os_master_user_password
  os_instance_type                = var.os_instance_type
  os_instance_count               = var.os_instance_count
  os_zone_awareness_enabled       = var.os_zone_awareness_enabled
  os_volume_size                  = var.os_volume_size
  os_auto_software_update_enabled = var.os_auto_software_update_enabled
  os_nori_package_id              = var.os_nori_package_id
  database_subnet_group_name      = module.network.database_subnet_group_name
  database_subnet_ids             = module.network.database_subnet_ids
  db_security_group_id            = module.network.db_security_group_id
}

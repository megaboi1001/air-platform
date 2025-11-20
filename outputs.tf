# Network outputs
output "vpc_id" {
  value = module.network.vpc_id
}

output "private_subnet_ids" {
  value = module.network.private_subnet_ids
}

output "public_subnet_ids" {
  value = module.network.public_subnet_ids
}

output "database_subnet_ids" {
  value = module.network.database_subnet_ids
}

# EKS outputs
output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "efs_id" {
  value = module.eks.efs_id
}

# Database outputs
output "rds_endpoint" {
  value = module.database.rds_endpoint
}

output "opensearch_endpoint" {
  value = module.database.opensearch_endpoint
}

# Bastion outputs
output "bastion_public_ip" {
  value = module.bastion.bastion_public_ip
}

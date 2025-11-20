output "rds_endpoint" {
  value = module.db.db_instance_endpoint
}

output "opensearch_endpoint" {
  value = module.opensearch.domain_endpoint
}

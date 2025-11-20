locals {
  major_engine_version = join(".", slice(split(".", var.db_engine_version), 0, 2))
}

module "db" {
  source                               = "terraform-aws-modules/rds/aws"
  version                              = "~> 6.0"
  identifier                           = var.rds_mysql_name
  engine                               = var.db_engine
  engine_version                       = var.db_engine_version
  family                               = "${var.db_engine}${local.major_engine_version}"
  major_engine_version                 = local.major_engine_version
  instance_class                       = var.db_instance_class
  allocated_storage                    = var.db_storage_size
  username                             = var.db_username
  password                             = var.db_password
  port                                 = var.db_port
  manage_master_user_password          = var.db_use_secret_manager
  manage_master_user_password_rotation = var.db_secret_manager_rotation
  multi_az                             = var.db_multi_az
  availability_zone                    = var.db_multi_az == false ? var.db_availability_zone : null
  db_subnet_group_name                 = var.database_subnet_group_name
  subnet_ids                           = var.database_subnet_ids
  vpc_security_group_ids               = [var.db_security_group_id]
  publicly_accessible                  = false

  parameters = [
    {
      name  = "log_bin_trust_function_creators"
      value = "1"
    },
    {
      name  = "max_connections"
      value = "{DBInstanceClassMemory/8000000}"
    },
    {
      name  = "time_zone"
      value = "Asia/Seoul"
    }
  ]

  maintenance_window                    = "Mon:00:00-Mon:03:00"
  backup_window                         = "03:00-06:00"
  enabled_cloudwatch_logs_exports       = ["error", "general", "slowquery"]
  create_cloudwatch_log_group           = true
  backup_retention_period               = 1
  skip_final_snapshot                   = true
  deletion_protection                   = true
  performance_insights_enabled          = false
  performance_insights_retention_period = 7
  create_monitoring_role                = true
  monitoring_interval                   = 60
  monitoring_role_name                  = "example-monitoring-role-name"
  monitoring_role_use_name_prefix       = true
  monitoring_role_description           = "Description for monitoring role"
}

module "opensearch" {
  source  = "terraform-aws-modules/opensearch/aws"
  version = "1.7.0"

  domain_name    = var.opensearch_name
  engine_version = var.os_engine_version

  cluster_config = {
    instance_type            = var.os_instance_type
    instance_count           = var.os_instance_count
    zone_awareness_enabled   = var.os_zone_awareness_enabled
    dedicated_master_enabled = false
  }

  security_group_rules = {
    opensearch_9200 = {
      type        = "ingress"
      ip_protocol = "tcp"
      from_port   = 9200
      to_port     = 9200
      cidr_ipv4   = var.company_ips_for_sg[0]
      description = "OpenSearch port 9200"
    }
    opensearch_443 = {
      type        = "ingress"
      ip_protocol = "tcp"
      from_port   = 443
      to_port     = 443
      cidr_ipv4   = var.vpc_cidr
      description = "OpenSearch HTTPS ingress for VPC"
    }
    opensearch_vpc = {
      type        = "ingress"
      ip_protocol = "tcp"
      from_port   = 9200
      to_port     = 9200
      cidr_ipv4   = var.vpc_cidr
      description = "OpenSearch port 9200 from VPC"
    }
  }

  advanced_security_options = {
    enabled                        = true
    internal_user_database_enabled = true
    master_user_options = {
      master_user_name     = var.os_master_user_name
      master_user_password = var.os_master_user_password
    }
  }

  access_policy_statements = [
    {
      effect = "Allow"

      principals = [{
        type        = "*"
        identifiers = ["*"]
      }]

      actions = ["es:*"]

      resources = ["*"]
    }
  ]

  ebs_options = {
    ebs_enabled = true
    volume_size = var.os_volume_size
    volume_type = "gp3"
  }

  encrypt_at_rest = {
    enabled = true
  }

  node_to_node_encryption = {
    enabled = true
  }

  domain_endpoint_options = {
    enforce_https       = true
    tls_security_policy = "Policy-Min-TLS-1-2-2019-07"
  }

  vpc_options = {
    subnet_ids         = slice(var.database_subnet_ids, 1, 2)
    security_group_ids = [var.db_security_group_id]
  }

  software_update_options = {
    auto_software_update_enabled = var.os_auto_software_update_enabled
  }

  auto_tune_options = {
    desired_state = "DISABLED"
  }

  timeouts = {
    create = "25m"
    update = "25m"
    delete = "25m"
  }

  tags = {
    Name    = "${var.project}-${var.env}-opensearch"
    Project = var.project
    Env     = var.env
  }
}

resource "aws_opensearch_package_association" "nori" {
  depends_on  = [module.opensearch]
  domain_name = var.opensearch_name
  package_id  = var.os_nori_package_id

  timeouts {
    create = "45m"
    delete = "45m"
  }

  lifecycle {
    create_before_destroy = true
    prevent_destroy       = true
  }
}

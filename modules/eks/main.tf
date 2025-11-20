data "aws_region" "current" {}
data "aws_availability_zones" "available" {}
data "aws_caller_identity" "current" {}

locals {
  cluster_name         = var.eks_cluster_name
  cidr                 = var.vpc_cidr
  account_id           = data.aws_caller_identity.current.account_id
  service_account_name = "terraform-eks-ebs-serviceaccount-${random_id.rng.hex}"
}

resource "random_id" "rng" {
  keepers = {
    first = "${timestamp()}"
  }
  byte_length = 8
}

resource "aws_efs_file_system" "eks-matilda-filesystem" {
  creation_token = "efs-${local.cluster_name}-token"

  tags = {
    Name = var.efs_name
  }
}

resource "aws_efs_mount_target" "alpha" {
  count           = length(var.private_subnet_ids)
  file_system_id  = aws_efs_file_system.eks-matilda-filesystem.id
  subnet_id       = var.private_subnet_ids[count.index]
  security_groups = [var.eks_cluster_security_group_id]
}

resource "aws_efs_access_point" "eks_matilda_ap" {
  file_system_id = aws_efs_file_system.eks-matilda-filesystem.id

  posix_user {
    gid = 1000
    uid = 1000
  }

  root_directory {
    path = var.nfs_server_path
    creation_info {
      owner_gid   = 1000
      owner_uid   = 1000
      permissions = "755"
    }
  }

  tags = {
    Name = var.efs_name
  }
}

module "eks" {
  source                                   = "terraform-aws-modules/eks/aws"
  version                                  = "20.37.1"
  cluster_name                             = local.cluster_name
  cluster_version                          = var.cluster_version
  vpc_id                                   = var.vpc_id
  subnet_ids                               = var.private_subnet_ids
  enable_cluster_creator_admin_permissions = true
  cluster_endpoint_public_access           = true
  create_node_iam_role                     = true

  node_iam_role_additional_policies = {
    ssm = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
  }

  eks_managed_node_group_defaults = {
    disk_size = "100"
    block_device_mappings = {
      xvda = {
        device_name = "/dev/xvda"
        ebs = {
          volume_size           = 100
          volume_type           = "gp3"
          iops                  = 3000
          throughput            = 150
          encrypted             = true
          delete_on_termination = true
        }
      }
    }
  }

  cluster_addons = {
    kube-proxy = {}
    coredns    = {}
    aws-ebs-csi-driver = {
      addon_version = "v1.52.1-eksbuild.1"
    }
    aws-efs-csi-driver = {
      addon_version = "v2.1.13-eksbuild.1"
    }
    eks-pod-identity-agent = {
      addon_version = "v1.3.9-eksbuild.5"
    }
    metrics-server = {
      addon_version = "v0.8.0-eksbuild.3"
    }
    cert-manager = {
      addon_version = "v1.19.1-eksbuild.1"
    }
    vpc-cni = {
      configuration_values = jsonencode({
        env = {
          ENABLE_PREFIX_DELEGATION = "true"
          WARM_PREFIX_TARGET       = "1"
        }
      })
    }
  }

  access_entries = var.create_eks_access_entry ? {
    for role_name in var.eks_cluster_access_entries : role_name => {
      principal_arn = "arn:aws:iam::${local.account_id}:role/${role_name}"

      policy_associations = {
        example = {
          policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = {
            type = "cluster"
          }
        }
      }
    }
  } : {}

  eks_managed_node_groups = {
    one = {
      name            = var.mgmt_node_group_name
      instance_types  = [var.mgmt_node_group_instance_type]
      use_name_prefix = false
      desired_size    = var.mgmt_node_group_desired_size
      min_size        = 0
      max_size        = max(1, var.mgmt_node_group_desired_size)

      schedules = var.mgmt_node_group_onoff ? {
        up = {
          scheduled_action_name = "scale-up-weekday"
          desired_size          = var.mgmt_node_group_desired_size
          min_size              = var.mgmt_node_group_desired_size
          max_size              = var.mgmt_node_group_desired_size
          recurrence            = var.scheduler_up_time
          time_zone             = "Asia/Ho_Chi_Minh"
        }
        down = {
          scheduled_action_name = "scale-down-weekday"
          desired_size          = 0
          min_size              = 0
          max_size              = 0
          recurrence            = var.scheduler_down_time
          time_zone             = "Asia/Ho_Chi_Minh"
        }
      } : {}

      key_name                     = var.pem_key_name
      iam_role_additional_policies = var.eks_node_group_iam_role_additional_policies
    }

    gpu = {
      name            = var.gpu_node_group_name
      instance_types  = [var.gpu_node_group_instance_type]
      desired_size    = var.gpu_node_group_desired_size
      min_size        = 0
      max_size        = max(1, var.gpu_node_group_desired_size)
      use_name_prefix = false
      ami_type        = var.gpu_node_group_ami_type

      schedules = var.gpu_node_group_onoff ? {
        up = {
          scheduled_action_name = "scale-up-weekday"
          desired_size          = var.gpu_node_group_desired_size
          min_size              = var.gpu_node_group_desired_size
          max_size              = var.gpu_node_group_desired_size
          recurrence            = var.scheduler_up_time
          time_zone             = "Asia/Ho_Chi_Minh"
        }
        down = {
          scheduled_action_name = "scale-down-weekday"
          desired_size          = 0
          min_size              = 0
          max_size              = 0
          recurrence            = var.scheduler_down_time
          time_zone             = "Asia/Ho_Chi_Minh"
        }
      } : {}

      key_name                     = var.pem_key_name
      iam_role_additional_policies = var.eks_node_group_iam_role_additional_policies

      labels = {
        role = "gpu"
      }
    }
  }
}

resource "aws_eks_pod_identity_association" "ebs_csi" {
  cluster_name    = module.eks.cluster_name
  namespace       = "kube-system"
  service_account = "ebs-csi-controller-sa"
  role_arn        = aws_iam_role.ebs_csi_pod_identity.arn
}

resource "aws_iam_role" "ebs_csi_pod_identity" {
  name = "${module.eks.cluster_name}-ebs-csi-pod-identity-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "pods.eks.amazonaws.com"
      }
      Action = [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ebs_csi_policy" {
  role       = aws_iam_role.ebs_csi_pod_identity.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
}

resource "aws_eks_pod_identity_association" "efs_csi" {
  cluster_name    = module.eks.cluster_name
  namespace       = "kube-system"
  service_account = "efs-csi-controller-sa"

  role_arn = aws_iam_role.efs_csi_pod_identity.arn
}

resource "aws_iam_role" "efs_csi_pod_identity" {
  name = "${module.eks.cluster_name}-efs-csi-pod-identity-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "pods.eks.amazonaws.com"
      }
      Action = [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
    }]
  })
}

resource "aws_iam_role_policy_attachment" "efs_csi_policy" {
  role       = aws_iam_role.efs_csi_pod_identity.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEFSCSIDriverPolicy"
}

module "ecr" {
  source                            = "terraform-aws-modules/ecr/aws"
  version                           = "2.4.0"
  for_each                          = toset(var.ecr_names)
  repository_name                   = each.value
  repository_image_tag_mutability   = "MUTABLE"
  repository_read_write_access_arns = [module.eks.cluster_iam_role_arn]

  repository_lifecycle_policy = jsonencode({
    rules = [
      {
        rulePriority = 1,
        description  = "Keep last 30 images",
        selection = {
          tagStatus     = "tagged",
          tagPrefixList = ["v"]
          countType     = "imageCountMoreThan",
          countNumber   = 30
        },
        action = {
          type = "expire"
        }
      }
    ]
  })
}

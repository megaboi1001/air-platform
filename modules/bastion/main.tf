# Data source for latest Ubuntu 22.04 LTS AMI
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_instance" "ec2_instance" {
  count                  = var.workbench_instance_count
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.workbench_instance_type
  key_name               = var.pem_key_name
  vpc_security_group_ids = [var.bastion_security_group_id]
  subnet_id              = var.subnet_id
  iam_instance_profile   = var.create_iam_instance_profile ? aws_iam_instance_profile.this[0].name : null

  associate_public_ip_address = true
  user_data = base64encode(templatefile("${path.module}/bastion-userdata.sh", {
    cluster_name = var.eks_cluster_name
    region       = var.region
  }))

  root_block_device {
    volume_type = var.workbench_volume_type
    volume_size = var.workbench_volume_size
  }

  tags = merge(var.tags, {
    Name = var.workbench_instance_name
  })
}

data "aws_iam_policy_document" "assume_role_policy" {
  count = var.create_iam_instance_profile ? 1 : 0

  statement {
    sid     = "EC2AssumeRole"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "this" {
  count                 = var.create_iam_instance_profile ? 1 : 0
  name                  = var.workbench_iam_role_name
  description           = "ec2 ssm role"
  assume_role_policy    = data.aws_iam_policy_document.assume_role_policy[0].json
  force_detach_policies = true
  tags                  = var.tags
}

resource "aws_iam_role_policy_attachment" "this" {
  for_each   = { for k, v in var.workbench_iam_role_policies : k => v if var.create_iam_instance_profile }
  policy_arn = each.value
  role       = aws_iam_role.this[0].name
}

resource "aws_iam_role_policy" "inline" {
  count = var.create_iam_instance_profile ? 1 : 0
  name  = "${var.workbench_iam_role_name}-eks-describe"
  role  = aws_iam_role.this[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowEKSDescribeCluster",
        Effect = "Allow",
        Action = [
          "eks:DescribeCluster"
        ],
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_instance_profile" "this" {
  count = var.create_iam_instance_profile ? 1 : 0

  role = aws_iam_role.this[0].name
  name = var.workbench_iam_role_name
  tags = var.tags
}



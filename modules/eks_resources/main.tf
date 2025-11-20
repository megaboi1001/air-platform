data "aws_caller_identity" "current" {}

resource "null_resource" "change-kubeconfig" {
  provisioner "local-exec" {
    working_dir = "${path.module}/kubeflow-patches"
    command     = "./change_kubeconfig.sh ${var.cluster_name} ${data.aws_caller_identity.current.account_id} ${var.region} ${var.profile}"
  }
}

data "http" "alb_controller_policy" {
  url = "https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/main/docs/install/iam_policy.json"
}

resource "aws_iam_policy" "aws_load_balancer_controller" {
  name        = "AWSLoadBalancerControllerIAMPolicy"
  path        = "/"
  description = "AWS Load Balancer Controller IAM Policy"
  policy      = data.http.alb_controller_policy.response_body
}

resource "aws_iam_role" "aws_load_balancer_controller_pod_identity_role" {
  name = "aws-load-balancer-controller-pod-identity-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "pods.eks.amazonaws.com"
        }
        Action = [
          "sts:AssumeRole",
          "sts:TagSession"
        ]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "aws_load_balancer_controller_attach" {
  role       = aws_iam_role.aws_load_balancer_controller_pod_identity_role.name
  policy_arn = aws_iam_policy.aws_load_balancer_controller.arn
}

resource "aws_eks_pod_identity_association" "aws_load_balancer_controller" {
  cluster_name    = var.cluster_name
  namespace       = "kube-system"
  service_account = "aws-load-balancer-controller"
  role_arn        = aws_iam_role.aws_load_balancer_controller_pod_identity_role.arn
}

resource "helm_release" "aws_load_balancer_controller" {
  depends_on = [aws_eks_pod_identity_association.aws_load_balancer_controller]

  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  namespace  = "kube-system"

  set = [
    {
      name  = "clusterName"
      value = var.cluster_name
    },
    {
      name  = "serviceAccount.create"
      value = "true"
    },
    {
      name  = "serviceAccount.name"
      value = "aws-load-balancer-controller"
    },
    {
      name  = "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn"
      value = ""
    }
  ]
}

resource "kubernetes_storage_class_v1" "efs_default" {
  depends_on = [null_resource.change-kubeconfig]
  metadata {
    name = "efs-client"
    annotations = {
      "storageclass.kubernetes.io/is-default-class" = "true"
    }
  }

  storage_provisioner = "efs.csi.aws.com"
  reclaim_policy      = "Retain"
  volume_binding_mode = "Immediate"

  parameters = {
    provisioningMode = "efs-ap"
    directoryPerms   = "777"
    gidRangeStart    = "1000"
    gidRangeEnd      = "2000"
    gid              = "1001"
    uid              = "1001"
    fileSystemId     = var.efs_id
    basePath         = var.nfs_server_path
    accessPointId    = var.efs_id
  }
}

resource "kubernetes_storage_class_v1" "postgres-sc" {
  depends_on = [null_resource.change-kubeconfig]
  metadata {
    name = "efs-postgres"
  }
  storage_provisioner = "efs.csi.aws.com"
  reclaim_policy      = "Retain"
  volume_binding_mode = "Immediate"
  parameters = {
    provisioningMode = "efs-ap"
    directoryPerms   = "777"
    gidRangeStart    = "1000"
    gidRangeEnd      = "2000"
    gid              = "1001"
    uid              = "1001"
    fileSystemId     = var.efs_id
    basePath         = var.nfs_server_path
    accessPointId    = var.efs_id
  }
}

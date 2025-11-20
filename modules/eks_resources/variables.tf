variable "region" {
  default = "us-east-1"
}

variable "profile" {
  default = ""
  type    = string
}

variable "nfs_server_path" {
  description = "nfs_server_path"
  type        = string
  default     = "/data"
}

# Inputs from EKS module
variable "cluster_name" {
  type = string
}

variable "cluster_oidc_issuer_url" {
  type = string
}

variable "cluster_identity_oidc_issuer_arn" {
  type = string
}

variable "efs_id" {
  type = string
}

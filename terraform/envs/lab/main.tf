provider "aws" {
  region = var.region

  default_tags {
    tags = merge({ Project = "shopops" }, var.tags)
  }
}

data "aws_iam_role" "lab_role" {
  name = "LabRole"
}


module "network" {
  source       = "../../modules/network"
  cluster_name = var.cluster_name
  az_names     = var.az_names
}

module "ecr" {
  source = "../../modules/ecr"
}


data "aws_caller_identity" "current" {}

module "eks" {
  source              = "../../modules/eks"
  cluster_name        = var.cluster_name
  kubernetes_version  = var.kubernetes_version
  lab_role_arn        = data.aws_iam_role.lab_role.arn
  public_subnet_ids   = module.network.public_subnet_ids
  admin_principal_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/voclabs"
}

module "data" {
  source = "../../modules/data"
}
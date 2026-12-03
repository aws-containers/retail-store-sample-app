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
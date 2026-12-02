provider "aws" {
  region = var.region

  default_tags {
    tags = merge({ Project = "shopops" }, var.tags)
  }
}

data "aws_iam_role" "lab_role" {
  name = "LabRole"
}

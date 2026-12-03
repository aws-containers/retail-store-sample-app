locals {
  ecr_repositories = [
    "retail-ui",
    "retail-catalog",
    "retail-cart",
    "retail-orders",
    "retail-checkout",
  ]
}

resource "aws_ecr_repository" "this" {
  for_each = toset(local.ecr_repositories)

  name                 = each.key
  image_tag_mutability = "MUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }
}
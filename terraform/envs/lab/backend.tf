terraform {
  backend "s3" {
    key            = "lab/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "shopops-tflock"
  }
}
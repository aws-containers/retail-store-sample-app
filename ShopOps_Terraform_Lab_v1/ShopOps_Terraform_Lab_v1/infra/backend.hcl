bucket         = "shopops-tfstate-797281815669-3195a2e8"
key            = "shopops/infra/terraform.tfstate"
region         = "us-east-1"
encrypt        = true
dynamodb_table = "shopops-terraform-locks"
use_lockfile   = true

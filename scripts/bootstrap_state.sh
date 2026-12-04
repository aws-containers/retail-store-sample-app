#!/usr/bin/env bash
set -euo pipefail

REGION="us-east-1"
TABLE_NAME="shopops-tflock"

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
BUCKET_NAME="shopops-tfstate-${ACCOUNT_ID}"

echo "Bootstrapping Terraform remote state in account ${ACCOUNT_ID} (${REGION})..."

# 1. Create S3 bucket (idempotent, no LocationConstraint in us-east-1)
if aws s3api head-bucket --bucket "${BUCKET_NAME}" 2>/dev/null; then
  echo "S3 bucket '${BUCKET_NAME}' already exists."
else
  echo "Creating S3 bucket '${BUCKET_NAME}'..."
  aws s3api create-bucket \
    --bucket "${BUCKET_NAME}" \
    --region "${REGION}"
fi

# 2. Enable Versioning
echo "Enabling versioning on '${BUCKET_NAME}'..."
aws s3api put-bucket-versioning \
  --bucket "${BUCKET_NAME}" \
  --versioning-configuration Status=Enabled

# 3. Enable Default Encryption (AES256)
echo "Enabling AES256 default encryption on '${BUCKET_NAME}'..."
aws s3api put-bucket-encryption \
  --bucket "${BUCKET_NAME}" \
  --server-side-encryption-configuration '{
    "Rules": [
      {
        "ApplyServerSideEncryptionByDefault": {
          "SSEAlgorithm": "AES256"
        }
      }
    ]
  }'

# 4. Block All Public Access
echo "Blocking all public access on '${BUCKET_NAME}'..."
aws s3api put-public-access-block \
  --bucket "${BUCKET_NAME}" \
  --public-access-block-configuration \
    BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

# 5. Create DynamoDB Lock Table (idempotent)
if aws dynamodb describe-table --table-name "${TABLE_NAME}" --region "${REGION}" >/dev/null 2>&1; then
  echo "DynamoDB table '${TABLE_NAME}' already exists."
else
  echo "Creating DynamoDB table '${TABLE_NAME}'..."
  aws dynamodb create-table \
    --table-name "${TABLE_NAME}" \
    --attribute-definitions AttributeName=LockID,AttributeType=S \
    --key-schema AttributeName=LockID,KeyType=HASH \
    --billing-mode PAY_PER_REQUEST \
    --region "${REGION}"

  echo "Waiting for DynamoDB table '${TABLE_NAME}' to become ACTIVE..."
  aws dynamodb wait table-exists --table-name "${TABLE_NAME}" --region "${REGION}"
fi

echo "Bootstrap complete! Bucket: ${BUCKET_NAME} | Table: ${TABLE_NAME}"

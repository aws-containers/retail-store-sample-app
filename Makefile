REGION ?= us-east-1
TF_DIR := terraform/envs/lab
LOCK_TABLE := shopops-tflock

.PHONY: bootstrap init up down

bootstrap:
	./scripts/bootstrap_state.sh

init:
	@ACCOUNT_ID=$$(aws sts get-caller-identity --query Account --output text); \
	BUCKET="shopops-tfstate-$${ACCOUNT_ID}"; \
	terraform -chdir=$(TF_DIR) init \
		-backend-config="bucket=$${BUCKET}" \
		-backend-config="key=lab/terraform.tfstate" \
		-backend-config="region=$(REGION)" \
		-backend-config="dynamodb_table=$(LOCK_TABLE)"

# Stubs - owner A replaces these in S1-M06
up:
	@echo 'TODO S1-M06: terraform apply + kubeconfig + ingress + gp3'

down:
	@echo 'TODO S1-M06: delete LBs/PVCs, terraform destroy, verify clean'
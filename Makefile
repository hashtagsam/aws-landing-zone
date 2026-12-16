# Run from the repo root. `make help` lists targets.
# NOTE: recipe lines must be indented with TABS.
SHELL := /usr/bin/env bash
.SHELLFLAGS := -euo pipefail -c
.DEFAULT_GOAL := help

REGION    ?= eu-west-2
STACK     ?= organization
STACKS    := organization security identity
BOOTSTRAP := terraform -chdir=terraform/bootstrap
TF         = terraform -chdir=terraform/$(STACK)
boot       = $(shell $(BOOTSTRAP) output -raw $(1) 2>/dev/null)

# Stacks read these as TF_VAR_*; values come from bootstrap outputs
export TF_VAR_state_bucket  = $(call boot,state_bucket)
export TF_VAR_plan_role_arn = $(call boot,plan_role_arn)

help: ## List targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  \033[36m%-16s\033[0m %s\n", $$1, $$2}'


##---------------------------------------------------------- setup
preflight: ## Check identity, and whether this account is already in an org
	@aws sts get-caller-identity --query '[Account,Arn]' --output text
	@aws organizations describe-organization --query 'Organization.[Id,MasterAccountId]' --output text 2>/dev/null \
	  || echo "Not in an organization yet - good, this account will become the management account."

bootstrap: ## Once: state bucket + CI roles (make bootstrap GITHUB_ORG=you [CREATE_OIDC=false])
	$(BOOTSTRAP) init
	$(BOOTSTRAP) apply -var github_org=$(GITHUB_ORG) -var create_github_oidc_provider=$(or $(CREATE_OIDC),true)


init: ## Write backend.hcl, then terraform init every stack
	printf 'bucket = "%s"\nregion = "%s"\nkms_key_id = "%s"\n' \
	  "$(call boot,state_bucket)" "$(REGION)" "$(call boot,state_kms_key_arn)" > terraform/backend.hcl
	for s in $(STACKS); do terraform -chdir=terraform/$$s init -reconfigure -backend-config=../backend.hcl; done


##---------------------------------------------------------- per stack (STACK=organization|security|identity)
plan: ## terraform plan for STACK, saved to tfplan
	$(TF) plan -out=tfplan

check: plan ## plan STACK, then run the conftest policy checks on it
	$(TF) show -json tfplan > terraform/$(STACK)/tfplan.json
	conftest test terraform/$(STACK)/tfplan.json -p policies/conftest

apply: ## Apply the saved plan for STACK
	$(TF) apply tfplan


##---------------------------------------------------------- inspect
status: ## Member accounts and SCPs
	aws organizations list-accounts --query 'Accounts[].[Name,Id,Status]' --output table
	aws organizations list-policies --filter SERVICE_CONTROL_POLICY --query 'Policies[].[Name,Id]' --output table

##---------------------------------------------------------- quality
lint: ## Same checks as CI (needs tflint, checkov, conftest)
	terraform fmt -recursive -check terraform
	tflint --init && for d in bootstrap organization security identity modules/account-baseline; do \
	  tflint --chdir=terraform/$$d --config=$(CURDIR)/.tflint.hcl; done
	checkov -d . --quiet --compact --config-file .checkov.yaml
	conftest verify -p policies/conftest

.PHONY: help preflight bootstrap init plan check apply status lint
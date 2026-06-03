.PHONY: init plan apply destroy fmt validate test

init:
	terraform init

plan:
	terraform plan

apply:
	terraform apply -auto-approve

destroy:
	terraform destroy -auto-approve

fmt:
	terraform fmt -recursive

validate:
	terraform validate

test:
	pytest tests/ -v

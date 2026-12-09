SHELL := /bin/bash

TF_DIR := terraform

# Set TF=tofu to run everything with OpenTofu instead.
TF ?= terraform

SHELL_SCRIPTS := $(wildcard scripts/*.sh) $(wildcard tests/scripts/*.sh) $(wildcard tests/scripts/fakes/*)

.PHONY: help fmt fmt-check validate test test-functions test-scripts lint scan docs check clean

help:
	@echo "Targets:"
	@echo "  fmt            - format terraform sources (writes)"
	@echo "  fmt-check      - check formatting without writing"
	@echo "  validate       - terraform validate every module and example"
	@echo "  test           - terraform test (mocked providers; no AWS credentials)"
	@echo "  test-functions - run the CloudFront Function tests with node"
	@echo "  test-scripts   - run the deploy script against a fake aws binary"
	@echo "  lint           - tflint, yamllint, shellcheck, actionlint"
	@echo "  scan           - trivy config + secret scan, checkov"
	@echo "  docs           - regenerate module input/output tables (needs terraform-docs)"
	@echo "  check          - fmt-check + validate + test + test-functions + test-scripts"
	@echo "  clean          - remove .terraform directories"
	@echo ""
	@echo "Variables: TF=$(TF)"

fmt:
	$(TF) fmt -recursive $(TF_DIR)

fmt-check:
	$(TF) fmt -check -recursive $(TF_DIR)

# A module that declares configuration_aliases cannot be validated on its
# own (there is no provider configuration to bind); `make test` and the
# examples validate it instead.
validate:
	@set -e; for d in $(TF_DIR)/modules/*/ $(TF_DIR)/examples/*/; do \
	  [ -f "$$d"versions.tf ] || continue; \
	  if grep -q configuration_aliases "$$d"versions.tf; then \
	    echo "== validate $$d: skipped (configuration_aliases; covered by test and examples)"; continue; \
	  fi; \
	  echo "== validate $$d"; \
	  $(TF) -chdir="$$d" init -backend=false -no-color >/dev/null; \
	  $(TF) -chdir="$$d" validate -no-color; \
	done

test:
	@set -e; for d in $(TF_DIR)/modules/*/ $(TF_DIR)/examples/*/; do \
	  if [ -d "$$d/tests" ]; then \
	    echo "== test $$d"; \
	    $(TF) -chdir="$$d" init -backend=false -no-color >/dev/null; \
	    $(TF) -chdir="$$d" test -no-color; \
	  fi; \
	done

# Node's built-in test runner; no npm install, no dependencies.
test-functions:
	node --test tests/functions/*.test.mjs

test-scripts:
	@set -e; for t in tests/scripts/test-*.sh; do \
	  [ -f "$$t" ] || continue; \
	  echo "== $$t"; bash "$$t"; \
	done

lint:
	@command -v tflint >/dev/null 2>&1 \
	  && { tflint --init && tflint --recursive --config="$$(pwd)/.tflint.hcl"; } \
	  || echo "tflint not installed, skipping"
	@command -v yamllint >/dev/null 2>&1 && yamllint . || echo "yamllint not installed, skipping"
	@command -v shellcheck >/dev/null 2>&1 \
	  && { [ -z "$(SHELL_SCRIPTS)" ] || shellcheck --severity=style $(SHELL_SCRIPTS); } \
	  || echo "shellcheck not installed, skipping"
	@command -v actionlint >/dev/null 2>&1 && actionlint || echo "actionlint not installed, skipping"

scan:
	trivy config --severity HIGH,CRITICAL --exit-code 1 --ignorefile .trivyignore $(TF_DIR)/
	trivy filesystem --scanners secret --exit-code 1 .
	checkov --directory $(TF_DIR)/ --config-file .checkov.yml

docs:
	@for d in $(TF_DIR)/modules/*/; do terraform-docs -c .terraform-docs.yml "$$d"; done

check: fmt-check validate test test-functions test-scripts

clean:
	find $(TF_DIR) -type d -name .terraform -prune -exec rm -rf {} +
	find $(TF_DIR) -name .terraform.lock.hcl -delete

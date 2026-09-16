#!/usr/bin/env bash
set -euo pipefail

ENV="${1:-}"
ACTION="${2:-apply}"

if [[ -z "$ENV" || ! "$ENV" =~ ^(dev|staging|prod)$ ]]; then
  echo "Usage: ./deploy.sh <dev|staging|prod> [plan|apply|destroy]"
  exit 1
fi

terraform init -reconfigure -backend-config="environments/${ENV}.backend.hcl"
terraform "${ACTION}" -var-file="environments/${ENV}.tfvars"

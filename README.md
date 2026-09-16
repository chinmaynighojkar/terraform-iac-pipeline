# Terraform IaC Deployment Pipeline

## Problem

Provisioning the ML stack (EC2 instance, S3 bucket, IAM role, security group) manually took
multi hour, error prone steps repeated by hand for every environment.

## Solution

Automated the whole stack with modular Terraform:

- **`modules/ec2`** — the ML instance, with an encrypted root volume and the IAM instance
  profile and security group attached.
- **`modules/s3`** — versioned, encrypted, private artifacts bucket.
- **`modules/iam`** — instance role scoped to that one S3 bucket only (no wildcard access).
- **`modules/security_group`** — SSH and Jupyter access restricted to a caller-supplied CIDR.

The same module code targets dev, staging, and prod through variable injection
(`environments/{dev,staging,prod}.tfvars` and matching `.backend.hcl` files for isolated
remote state per environment) rather than duplicated `.tf` files per environment.

`./deploy.sh <dev|staging|prod>` wraps `terraform init` (pointed at that environment's state
backend) and `terraform plan`/`apply` (with that environment's vars) behind a single command.

GitHub Actions (`.github/workflows/terraform.yml`) runs `terraform plan` on every pull request
and `terraform apply` on merge to `main`, catching configuration drift before it reaches
production. The apply job uses a GitHub Environment per target so `prod` can be gated behind a
required reviewer.

## Outcome

- Manual multi hour setup reduced to one command per environment.
- Every merge is plan-checked and applied automatically, with drift caught before production.
- One codebase serves three environments with no duplicated Terraform code.

## Usage

```bash
# one-time: create the remote state bucket referenced in environments/*.backend.hcl,
# and an EC2 key pair matching each environment's tfvars key_name

./deploy.sh dev plan     # review changes
./deploy.sh dev apply    # provision (prompts for confirmation)
./deploy.sh dev destroy  # tear down
```

Required AWS credentials: locally via `aws configure`, in CI via the `AWS_ACCESS_KEY_ID` and
`AWS_SECRET_ACCESS_KEY` repository secrets.

## Scope note

`allowed_cidr` in the `dev`/`staging` tfvars defaults to `0.0.0.0/0` as a placeholder — restrict
it to a real IP or VPN CIDR before applying. This is a personal portfolio project, not a
production deployment: it demonstrates modular Terraform, environment separation, and a CI
plan/apply gate, not a hardened multi-account AWS landing zone.

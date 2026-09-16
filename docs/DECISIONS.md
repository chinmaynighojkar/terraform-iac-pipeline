# Architecture Decision Record

This document records the design decisions behind the pipeline and the reasoning for each one,
in the order a reader would hit them. Each entry states the problem, the choice made, and the
alternative that was rejected and why.

## 1. Variable file injection instead of Terraform workspaces

**Problem.** One codebase needs to target dev, staging, and prod without three copies of the
same `.tf` files.

**Decision.** One root module, three `.tfvars` files (`environments/{dev,staging,prod}.tfvars`)
and three backend config files (`environments/{dev,staging,prod}.backend.hcl`), selected at
`terraform init` and `terraform plan/apply` time with `-backend-config` and `-var-file`.

**Rejected alternative.** Terraform workspaces (`terraform workspace select prod`). Workspaces
share a single backend configuration block and only vary state file paths within it, which makes
it easy to apply the wrong workspace's variables against the wrong state if a step is missed
manually. Separate backend config files force the environment choice to be explicit on every
command, so a mistake shows up as a missing or wrong flag, not a silent cross environment apply.

## 2. Module boundaries follow AWS service boundaries, not application layers

**Problem.** Four AWS resource types need to compose without one giant `main.tf`.

**Decision.** One module per AWS service: `ec2`, `s3`, `iam`, `security_group`. The root module
wires them together and passes outputs between them (for example, the S3 bucket ARN into the IAM
module, the instance profile name into the EC2 module).

**Reasoning.** Each module maps to one thing a reviewer or a future maintainer needs to reason
about independently. Anyone auditing IAM permissions opens `modules/iam` and sees the complete
policy, not policy statements scattered across a monolithic file. This also keeps each module
independently testable with `terraform plan` against a stub root module, though that harness is
not built here since the project is a single environment target today.

## 3. IAM role scoped to one S3 bucket, not account wide access

**Problem.** The EC2 instance needs to read and write ML artifacts in S3.

**Decision.** `modules/iam` builds a policy document naming the exact bucket ARN and its
`/*` object path, granting only `s3:GetObject`, `s3:PutObject`, and `s3:ListBucket`.

**Rejected alternative.** Attaching `AmazonS3FullAccess` to the instance role. That would let a
compromised instance read or delete every bucket in the account, not just its own artifacts.
Scoping the resource ARN in the policy document is the standard least privilege pattern and costs
nothing extra to implement once the bucket ARN is available as a module output.

## 4. Security group CIDR is a variable, not a hardcoded value, and defaults to a flagged placeholder

**Problem.** SSH and Jupyter access need to be restricted to a known source, but that source
differs by whoever is running the pipeline and from where.

**Decision.** `allowed_cidr` is a required variable, set per environment in each `.tfvars` file.
The checked in default is `0.0.0.0/0` with a comment telling the operator to replace it before
applying.

**Reasoning.** Hardcoding a real IP into the repository would break for the next person to clone
it and would go stale the moment that IP changes. A flagged placeholder makes the gap visible in
code review rather than silently shipping an open security group. This is called out again in the
README security section so it is not missed.

## 5. Deploy script prompts for confirmation, it does not auto approve

**Problem.** `terraform apply` needs to run behind a single command for the "single command
setup" claim, but `-auto-approve` removes the last human checkpoint before AWS resources are
created and billed.

**Decision.** `deploy.sh` runs `terraform apply` without `-auto-approve`. The single command
still does the init and points at the right var file and backend, but Terraform's own interactive
`yes` prompt remains.

**Reasoning.** A single command should reduce repetitive setup steps, not remove the one
confirmation step that exists specifically to catch a wrong environment or an unreviewed plan
before real infrastructure changes. This mirrors how CI pipelines gate `apply` behind an approval
step even when the rest of the pipeline is fully automated.

## 6. CI runs plan on every pull request, apply only on merge to main

**Problem.** Configuration drift should be caught before it reaches any real environment, and
changes to shared infrastructure should go through the same review gate as application code.

**Decision.** `.github/workflows/terraform.yml` runs `terraform plan` on every pull request
targeting `main`, and `terraform apply` only after a merge to `main` (or an explicit manual
dispatch for staging or prod). The apply job uses a GitHub Environment per target, so `prod` can
carry a required reviewer rule independent of the pull request review that already happened.

**Reasoning.** This matches the standard pattern for infrastructure change management, plan is a
read only preview attached to the code review, apply is a separate, audited action gated on that
review having passed. Nobody applies from their own machine with local, possibly stale
credentials.

## 7. Instance type is a variable per environment, not a single constant

**Problem.** Dev needs to be cheap to run repeatedly, staging needs to resemble production
closely enough to catch real issues, and prod needs headroom.

**Decision.** `instance_type` lives in each environment's `.tfvars` file (`t3.micro` for dev,
`t3.large` for staging, `m5.xlarge` for prod), not as a fixed value in the module.

**Reasoning found during first deploy.** The first apply against a real AWS account failed with
`InvalidParameterCombination: The specified instance type is not eligible for Free Tier` on
`t3.medium`. Checking `aws ec2 describe-instance-types --filters Name=free-tier-eligible,Values=true`
showed `t3.micro` was the eligible type in this account and region. This is recorded here because
it is exactly the kind of environment specific constraint the variable file pattern exists to
absorb, dev's instance type is a cost and eligibility decision, not an architectural one, so it
belongs in `dev.tfvars`, not in `modules/ec2`.

## 8. State bucket is versioned and blocks public access, created once outside Terraform

**Problem.** Terraform's own state file needs somewhere to live before Terraform can manage
anything else, which means it cannot be created by the same Terraform run that uses it.

**Decision.** The state bucket (`ml-stack-terraform-state`) is created once with the AWS CLI,
with versioning enabled and all four public access block settings turned on, before the first
`terraform init`.

**Reasoning.** Versioning gives a recovery path if a state file is corrupted or overwritten.
Blocking public access on a bucket holding infrastructure state, which can include resource IDs
and configuration details, is a baseline control regardless of whether anything in it is
currently sensitive.

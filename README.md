# Terraform IaC Deployment Pipeline

Modular Terraform that provisions an ML stack (EC2 instance, S3 bucket, IAM role, security group)
on AWS, targets dev, staging, and prod from one codebase, and deploys through a GitHub Actions
plan and apply gate instead of local, unaudited applies.

## Overview

**Problem.** Provisioning the ML stack manually took multi hour, error prone steps, repeated by
hand for every environment, with no record of what was actually run or reviewed.

**Solution.** Four Terraform modules, one per AWS service, wired together by a root module and
parameterised per environment through variable files, deployed through a single wrapper script
locally and through a reviewed CI pipeline for shared environments.

**Outcome.** Manual multi hour setup reduced to one command per environment. Every pull request
is plan checked before merge, and every merge to `main` applies automatically with drift caught
before it reaches production. One codebase serves three environments with no duplicated Terraform
code.

Every design choice below has its full reasoning, including the alternative considered and why it
was rejected, recorded in [`docs/DECISIONS.md`](docs/DECISIONS.md).

## Architecture

```
                      environments/{dev,staging,prod}.tfvars
                      environments/{dev,staging,prod}.backend.hcl
                                      |
                                      v
main.tf  --------------------------------------------------------------
  |                                                                    |
  v                                                                    v
module.s3                                                        module.security_group
(versioned, encrypted,                                           (SSH + Jupyter,
 private artifacts bucket)                                        caller supplied CIDR)
  |                                                                    |
  v                                                                    |
module.iam  <-- bucket ARN                                            |
(role scoped to that                                                  |
 one bucket only)                                                     |
  |                                                                    |
  v                                                                    v
                          module.ec2
                (ML instance, encrypted root volume,
                 IAM instance profile + security group attached)
```

The S3 bucket is created first so its ARN can be passed into the IAM module, which scopes the
instance role to that bucket alone rather than granting account wide S3 access. The security
group and the instance profile are both passed into the EC2 module, which is why EC2 sits last
in the dependency graph even though it is the resource the whole stack exists to run.

## Repository structure

```
main.tf, variables.tf, outputs.tf   Root module, wires the four modules together
modules/ec2                         The ML instance
modules/s3                          Artifacts bucket
modules/iam                         Instance role, scoped to the S3 bucket above
modules/security_group              SSH and Jupyter access
environments/*.tfvars               Per environment variables (instance type, CIDR, and so on)
environments/*.backend.hcl          Per environment remote state location
deploy.sh                           Single command wrapper around init and plan or apply
.github/workflows/terraform.yml     CI plan on pull request, CI apply on merge to main
docs/DECISIONS.md                   Why each design choice was made, and what was rejected
CONTRIBUTING.md                     Branch, review, and deploy workflow
```

## Getting started

Prerequisites: Terraform 1.5 or later, AWS CLI v2, an AWS account, and a configured AWS profile
(`aws configure`).

One time setup, done outside Terraform since the state backend must exist before Terraform can
use it (see [decision 8](docs/DECISIONS.md#8-state-bucket-is-versioned-and-blocks-public-access-created-once-outside-terraform)):

```bash
aws s3api create-bucket --bucket <your-state-bucket-name> --region eu-west-1 \
  --create-bucket-configuration LocationConstraint=eu-west-1
aws s3api put-bucket-versioning --bucket <your-state-bucket-name> \
  --versioning-configuration Status=Enabled
aws s3api put-public-access-block --bucket <your-state-bucket-name> \
  --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

aws ec2 create-key-pair --key-name <your-key-name> --region eu-west-1 \
  --query 'KeyMaterial' --output text > ~/.ssh/<your-key-name>.pem
chmod 400 ~/.ssh/<your-key-name>.pem
```

Update `environments/dev.backend.hcl` and `environments/dev.tfvars` (and staging or prod, if used)
to reference the bucket and key pair you just created, then:

```bash
./deploy.sh dev plan     # read only, shows what would change
./deploy.sh dev apply    # provisions, prompts for a typed "yes" before anything is created
./deploy.sh dev destroy  # tears down, also prompts for confirmation
```

`allowed_cidr` in each `.tfvars` file defaults to `0.0.0.0/0` as a flagged placeholder. Set it to
your own IP or VPN CIDR before applying. See the Security section below.

## Environments

The same `.tf` files serve all three environments. Only the inputs change:

| Environment | Instance type | Purpose |
|---|---|---|
| dev | t3.micro | Cheap, disposable, used for iteration and testing |
| staging | t3.large | Closer to production sizing, used to validate changes before prod |
| prod | m5.xlarge | Production sizing |

State is isolated per environment through separate backend configuration files, so a plan or
apply against one environment can never read or write another environment's state by accident.

## Workflow

Pull requests trigger `terraform plan` against dev in CI. Merges to `main` trigger `terraform
apply` against dev automatically. Staging and prod are applied only through a manual workflow
dispatch, each gated by its own GitHub Environment approval rule, so a production change always
requires a deliberate, separately authorised action, not just a merge.

See [`CONTRIBUTING.md`](CONTRIBUTING.md) for the full branch, review, and deploy process, and the
reasoning behind separating plan and apply into distinct CI jobs.

Required AWS credentials: locally through `aws configure`, in CI through the
`AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` repository secrets.

## Security

- The EC2 instance role is scoped to one S3 bucket, not account wide access (decision 3).
- The S3 bucket blocks public access, is encrypted at rest, and is versioned.
- The state bucket is versioned and blocks public access, since it can hold resource
  configuration details even though it holds no application data.
- `allowed_cidr` ships as a flagged `0.0.0.0/0` placeholder, not a real IP, so the gap is visible
  in code review rather than silently shipping an open security group (decision 4).
- `deploy.sh` never uses `-auto-approve`. Every apply and destroy requires a typed confirmation
  (decision 5).

## Scope note

This is a personal portfolio project, not a production deployment. It demonstrates modular
Terraform, environment separation, least privilege IAM, and a CI plan and apply gate. It is not a
hardened multi account AWS landing zone, and does not include monitoring, alerting, or automated
backup beyond S3 versioning.

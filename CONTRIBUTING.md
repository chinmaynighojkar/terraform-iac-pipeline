# Contributing

This is a personal portfolio project, but the workflow below follows the same pattern used for
infrastructure changes on a real engineering team, so it doubles as a demonstration of that
process.

## Branching and pull requests

1. Branch off `main` with a short, descriptive name (`add-cloudwatch-alarms`,
   `fix-ec2-instance-type`).
2. Make the change and run `terraform fmt -recursive` and `terraform validate` locally before
   opening a pull request, so formatting and syntax issues never reach CI.
3. Open a pull request into `main`. This triggers the `plan` job in
   `.github/workflows/terraform.yml`, which runs `terraform plan` against the `dev` environment
   and posts the result as a CI check. Nothing is created or changed at this stage, plan is read
   only.
4. A reviewer reads the code diff and the plan output together. The plan output is the ground
   truth for what will actually happen in AWS, the code diff is the reasoning for why.
5. Once the pull request is approved and merged, the `apply` job runs automatically against
   `dev`. Staging and prod are never applied automatically on merge, they are triggered
   deliberately through the workflow's manual dispatch input, each gated by its own GitHub
   Environment approval rule.

## Why plan and apply are separate jobs, not one step

A reviewer approving a pull request is approving the code, not necessarily re-running the plan
themselves. Keeping plan as its own CI step means the exact plan a reviewer saw is the one
recorded in that pull request's check history, not a new plan generated later that could differ
if something else changed the account state in between.

## Making a design decision

If a change affects module boundaries, IAM scope, networking, or the environment strategy, add an
entry to `docs/DECISIONS.md` in the same pull request, following the existing format: problem,
decision, and the alternative that was considered and rejected. The goal is that anyone reading
the repository later, including an interviewer, can see why the current design was chosen and not
just what it is.

## Local testing before opening a pull request

```
terraform fmt -recursive
terraform init -backend=false
terraform validate
./deploy.sh dev plan
```

`deploy.sh dev plan` requires AWS credentials configured locally (`aws configure`). It does not
require `apply` to have ever been run, plan works against a clean environment.

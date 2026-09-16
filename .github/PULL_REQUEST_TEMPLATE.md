## What changed and why

<!-- The problem this solves, not just the resources touched. -->

## Plan output

<!-- Paste the relevant part of the CI plan job's output, or confirm it matches what you expect. -->

## Checklist

- [ ] `terraform fmt -recursive` run locally
- [ ] `terraform validate` passes locally
- [ ] CI plan job output reviewed, no unexpected resource changes
- [ ] `docs/DECISIONS.md` updated if this changes module boundaries, IAM scope, networking, or
      the environment strategy
- [ ] No secrets, access keys, or `.tfstate` files included in the diff

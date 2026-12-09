---
name: Bug report
about: Something does not work as documented
title: ""
labels: bug
assignees: ""
---

## What happened

<!-- The actual error. For a failed workflow, the step and its log.
For an AWS error, the operation name and message. Redact account IDs,
bucket names, distribution IDs and hostnames. -->

## What you expected

## Which part

- [ ] `static-site` module
- [ ] `deploy-role` module
- [ ] `deploy` action / `scripts/deploy.sh`
- [ ] CloudFront Function (`spa` or `static` mode)
- [ ] Example workflow or Terraform example
- [ ] Documentation

## Environment

- Terraform or OpenTofu version:
- AWS provider version:
- Commit or tag of spa-cloudfront-deploy you use:
- Framework and build tool (Vite, Next export, Hugo...):

## Checked already

- [ ] This is not one of the documented limitations in
      [`docs/limitations.md`](../../docs/limitations.md)

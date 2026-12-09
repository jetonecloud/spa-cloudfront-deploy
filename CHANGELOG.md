# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project follows [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.0] - 2026-12-09

Initial release.

### Added

- `static-site` module: private, versioned, SSE-S3 bucket readable only
  by its distribution through origin access control; CloudFront
  distribution with HTTP/2 and HTTP/3, a viewer-request function for
  `spa` or `static` routing, a cache policy that honours object
  `Cache-Control`, security headers, optional CSP, WAF, access logs and
  404 page; optional us-east-1 ACM certificate with Route 53 validation
  and A/AAAA aliases.
- `deploy-role` module: GitHub OIDC provider (optional) and a role
  trusted for exact `repo:<owner/repo>:environment:<env>` subjects,
  limited to listing and writing one bucket and invalidating one
  distribution.
- `deploy` composite action and `scripts/deploy.sh`: assets first with
  an immutable `Cache-Control`, revalidated files second, optional prune,
  invalidation with optional wait, dry run, and input validation before
  any AWS call.
- Example Terraform root and example GitHub workflow with a credential-free
  build job.
- Tests: `terraform test` for both modules and the example against mocked
  providers, node tests for both CloudFront Functions, and script tests
  against a fake `aws`.
- CI: fmt, validate and test on Terraform and OpenTofu, function tests,
  tflint, shellcheck, actionlint, yamllint, Trivy and Checkov.

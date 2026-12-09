# Contributing

Thanks for considering a contribution. This kit creates an AWS role that
GitHub Actions assumes to publish a public website, so please weigh
changes accordingly.

## Ground rules

- **Never widen the deploy role.** It has five actions on three ARNs.
  The test in `terraform/modules/deploy-role/tests/` lists them exactly;
  a new one needs a test change, a reason, and a link to the AWS service
  authorization page.

- **Never loosen the OIDC trust.** Exact subjects, bound to an
  environment, `StringEquals`, no wildcards. The tests check it.

- **Keep the bucket private to its distribution.** Every Allow in the
  bucket policy is conditioned on the distribution ARN.

- **Inputs reach shell through `env:`.** Never put `${{ inputs.* }}` or
  `${{ github.event.* }}` inside a `run:` script. `deploy.sh` validates
  every input before its first AWS call.

- **Never add a fixed monthly cost by default.** State any cost in the
  variable description and in `docs/cost.md`.

- **Check AWS documentation, don't rely on memory.** How CloudFront
  treats `Cache-Control`, what a function may change, which actions
  support resource-level permissions: link the AWS page in the PR.

- **Be honest about limits.** If S3, CloudFront or GitHub cannot do
  something, say so in `docs/limitations.md`, with the workaround.

- **Explain every skip.** Every `.trivyignore` entry and Checkov skip
  carries its reason.

## Development

Nothing below needs AWS credentials.

```sh
make fmt              # format
make check            # fmt-check, validate, terraform test, function and script tests
make check TF=tofu    # the same with OpenTofu
make lint             # tflint, yamllint, shellcheck, actionlint
make scan             # trivy, checkov
make docs             # regenerate module input/output tables (terraform-docs)
```

- Modules and the example have `tests/` directories with
  `terraform test` files against `mock_provider`.
- The CloudFront Functions are tested with node's built-in runner in
  `tests/functions/`. CloudFront runs them as plain scripts (no modules,
  cloudfront-js-2.0), so keep them that way.
- `deploy.sh` is tested in `tests/scripts/` against a fake `aws` binary
  on `PATH` that records every argument.

Add a test for anything you add.

## Pull requests

1. **One concern per PR.**
2. **Update the docs in the same PR.**
3. **Add or update a test.**
4. **Say what you tested against**: `make check`, and whether you
   deployed a real site, with which framework and mode.
5. **CI must pass.** `validate.yml` needs no AWS credentials and never
   will.

### Commit messages

[Conventional Commits](https://www.conventionalcommits.org/):
`feat:`, `fix:`, `docs:`, `test:`, `ci:`, `chore:`. Say what changed and
why. The why matters more here.

## Good first contributions

- **Redirects** in the CloudFront Function from a small map variable,
  with tests.
- **CloudFront log delivery to CloudWatch or S3 (v2)** behind a
  variable, replacing the legacy logging option.
- **A `rollback` input** that restores the previous version of every
  object from the bucket's version history.
- **A per-branch staging site**: a second `static-site` and an
  environment per branch, documented as an example.

## Reporting bugs vs. security issues

Regular bugs: open a GitHub issue.

Security issues, such as a way for the deploy role to reach another
bucket, or for anyone but the distribution to read the bucket: see
[SECURITY.md](SECURITY.md). Please do not open a public issue.

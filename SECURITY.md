# Security Policy

## Supported versions

This project ships as Terraform source, a composite action and a shell
script, not as a running service. Security fixes land on `main` and are
called out in [CHANGELOG.md](CHANGELOG.md). Re-apply the modules and move
your workflow's pinned SHA forward.

## Reporting a vulnerability

**Please do not open a public GitHub issue for a security vulnerability.**

Preferred: GitHub's private vulnerability reporting for this repository
(**Security** tab → **Report a vulnerability**).

Alternative: email **security@usejetone.com** with a description, its
impact, steps to reproduce, and any suggested fix.

We aim to acknowledge within 5 business days and to agree a disclosure
timeline with you before any public write-up.

## What counts as a security issue here

**In scope:**

- A way for the deploy role to act on anything but its bucket and
  distribution.
- An OIDC trust policy that accepts a subject it should not (another
  repository, another environment, a fork).
- A way to read the bucket other than through its own distribution.
- An action input that reaches a shell unescaped, or that makes
  `deploy.sh` write outside the bucket.
- Anything that puts credentials into Terraform outputs, logs or CI
  artefacts.
- A CI change that lets a pull request to this repository reach AWS
  credentials.

**Out of scope** (please use regular issues):

- That the site's files are public. It is a website.
- Limitations listed in [docs/limitations.md](docs/limitations.md), such
  as TLSv1 on the default `*.cloudfront.net` certificate.
- Weaknesses in your site's own code or Content-Security-Policy.
- Settings you loosened from the defaults.

## Our own security posture

- **No AWS credentials in CI.** `validate.yml` has `contents: read` and no
  `id-token`; every test runs against mocked providers or a fake CLI.
- **GitHub Actions are pinned by commit SHA**, with the version in a
  trailing comment, in CI, the composite action and the example.
- **Trivy is pinned and checksum-verified** before it runs; Checkov is
  pinned by version.
- **The AWS provider is pinned** with an upper bound.

# spa-cloudfront-deploy

Ship a single-page app or a static site to a private S3 bucket behind
CloudFront, from GitHub Actions, with the right cache headers on every
file and a CloudFront invalidation at the end.

GitHub Actions reaches AWS through OIDC, so no access keys are stored in
GitHub. The role it assumes can write one bucket and invalidate one
distribution, and nothing else.

## What you get

- **A `static-site` Terraform module**: a private, versioned S3 bucket that
  only its CloudFront distribution can read (origin access control), a
  CloudFront Function that makes client-side routes or `/about/` URLs
  work, security headers, and optionally an ACM certificate and Route 53
  records for your domain.
- **A `deploy-role` Terraform module**: the GitHub OIDC role, trusted for
  `repo:<owner/repo>:environment:production` exactly.
- **A `deploy` GitHub action**: uploads hashed assets first with a
  one-year immutable `Cache-Control`, then HTML with one browsers
  revalidate, optionally prunes old files, then invalidates and waits.
- **An example workflow** that builds without credentials and deploys
  from the build artifact.

## What it is not

Not a hosting platform. There are no per-PR preview sites, no server-side
rendering, no edge redirects file, and no multi-site bucket. It is one
bucket, one distribution and one role per site. For containers, see
[ecs-fargate-service](https://github.com/jetonecloud/ecs-fargate-service)
and [pr-preview-envs](https://github.com/jetonecloud/pr-preview-envs).

## Know this first

**Files not matched by `revalidate-patterns` are cached for a year,
everywhere, and an invalidation does not reach browsers.** That is right
for Vite, webpack, Angular and Next.js build output, where asset names
carry a content hash (`app.3f9c2b.js`). It is wrong for a file you change
under the same name, like `/images/logo.png`: visitors who have it keep
the old one. Hash those names, or add them to `revalidate-patterns`. See
[`docs/caching.md`](docs/caching.md).

## Getting started

You need Terraform or OpenTofu 1.7+, an AWS account, and a build that
writes a directory with `index.html` in it. A Route 53 hosted zone if you
want your own domain.

1. Apply the example once, as someone with admin rights:

   ```sh
   git clone https://github.com/jetonecloud/spa-cloudfront-deploy.git
   cd spa-cloudfront-deploy/terraform/examples/spa

   cp terraform.tfvars.example terraform.tfvars
   $EDITOR terraform.tfvars        # mode, domain, github_repositories
   terraform init && terraform apply
   terraform output github_environment_variables
   ```

   The first apply takes 5 to 15 minutes, most of it CloudFront and the
   certificate validation.

2. In the site's GitHub repository, create an environment named
   `production`, limit its deployment branches to `main`, and add the four
   variables from that output (`SITE_ROLE_ARN`, `SITE_AWS_REGION`,
   `SITE_BUCKET`, `SITE_DISTRIBUTION_ID`). None of them is a secret.

3. Copy [`examples/github-workflows/deploy.yml`](examples/github-workflows/deploy.yml)
   to `.github/workflows/deploy.yml`, set your build command and output
   directory, and pin the action to a commit SHA.

4. Push to `main`. The site is live when the job finishes.

### Modes

| `mode` | For | `/dashboard` | `/about/` | `/app.js` (missing) |
|---|---|---|---|---|
| `spa` | React, Vue, Svelte, Angular | `/index.html` | `/index.html` | 404 |
| `static` | Hugo, Astro, Jekyll, Eleventy, Next export | `/dashboard/index.html` | `/about/index.html` | 404 |

A missing file is a real 404 in both modes. This kit does not use the
common "send every 403/404 to `index.html` with status 200" trick, which
serves HTML in place of a missing script and tells crawlers every URL
exists.

### Action inputs

| Input | Default | |
|---|---|---|
| `role-arn` | required | `deploy-role`'s `role_arn` |
| `aws-region` | required | the bucket's region |
| `bucket` | required | `static-site`'s `bucket_name` |
| `distribution-id` | required | `static-site`'s `distribution_id` |
| `source-dir` | `dist` | build output |
| `asset-cache-control` | `public, max-age=31536000, immutable` | everything else |
| `html-cache-control` | `public, max-age=0, s-maxage=86400, must-revalidate` | files matching `revalidate-patterns` |
| `revalidate-patterns` | `*.html sw.js manifest.json robots.txt sitemap.xml favicon.ico .well-known/*` and a few more | unhashed files |
| `prune` | `false` | delete objects not in this build |
| `invalidation-paths` | `/*` | one path toward the free 1,000 a month |
| `wait` | `true` | wait for the invalidation to complete |
| `dry-run` | `false` | `s3 sync --dryrun`, no invalidation |
| `require-index` | `true` | refuse a directory without `index.html` |

Output: `invalidation-id`. Module inputs and outputs are in
[`static-site`](terraform/modules/static-site/README.md) and
[`deploy-role`](terraform/modules/deploy-role/README.md).

## Cost

For a small site, **close to nothing**: the CloudFront always-free tier
covers 1 TB out and 10 million requests a month, the certificate is
free, and the first 1,000 invalidation paths a month are free (`/*` is
one). Add $0.50/month for a Route 53 zone. See [`docs/cost.md`](docs/cost.md).

## Limits

- Routes with a dot in the last segment (`/users/jane.doe`) look like
  files to the `spa` rewrite and get a 404.
- A deploy is not atomic. Old HTML can be served for the minute or two an
  invalidation takes.
- `prune` deletes chunks that tabs open on the previous build may still
  ask for. It is off by default.
- Rollback is re-running the deploy for an older commit.

More in [`docs/limitations.md`](docs/limitations.md) and
[`docs/design.md`](docs/design.md).

## More

[CONTRIBUTING.md](CONTRIBUTING.md) · [SECURITY.md](SECURITY.md) ·
[CHANGELOG.md](CHANGELOG.md) · Apache-2.0, see [LICENSE](LICENSE).

Maintained by [Jet1](https://jetonecloud.com), a managed DevOps team.
[Book a 20-minute call](https://jetonecloud.com/book).

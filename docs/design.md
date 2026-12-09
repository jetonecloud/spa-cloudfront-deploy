# Design

```
 GitHub Actions                         AWS
 ──────────────                         ───
 build job (no AWS access)
   npm ci && npm run build
   upload-artifact dist/
          │
 deploy job (environment: production, id-token: write)
   download-artifact dist/
   OIDC token ──────────────▶ STS AssumeRoleWithWebIdentity
                                  │  trusts repo:<owner/repo>:environment:production
                                  ▼
                              deploy role
                                  │ s3:ListBucket, PutObject, DeleteObject
   scripts/deploy.sh ───────────▶ S3 bucket (private, versioned)
                                  │ cloudfront:CreateInvalidation, GetInvalidation
                     ───────────▶ CloudFront distribution
                                        │
 visitor ──HTTPS──▶ CloudFront ──viewer-request function (rewrite)──▶ cache
                                        │ miss
                                        └──SigV4 (origin access control)──▶ S3
```

## Decisions

### Origin access control, not a website endpoint

The S3 website endpoint is HTTP-only and needs a public bucket. Here the
bucket blocks all public access and its policy allows `s3:GetObject` and
`s3:ListBucket` to the CloudFront service principal, conditioned on this
distribution's ARN. Another distribution, even in the same account,
cannot read it.

`s3:ListBucket` is there so S3 answers 404 for a missing key. Without it
S3 answers 403, and the site would show "Access Denied" for a typo in a
URL.

### A CloudFront Function, not custom error responses

The usual SPA recipe maps 403 and 404 to `/index.html` with status 200.
That has two costs: a missing `app.js` is served as HTML (the browser
reports a MIME type error, not a 404), and every URL, real or not,
returns 200 to crawlers and uptime checks.

Instead, a viewer-request function rewrites only paths that look like
routes. In `spa` mode, a path whose last segment has no extension
becomes `/index.html`; in `static` mode, `/about` and `/about/` become
`/about/index.html`. Paths that look like files pass through, and a
missing file is a 404. CloudFront Functions cost $0.10 per million
invocations, and the first 2 million a month are in the free tier.

The functions are plain JavaScript files in
`terraform/modules/static-site/functions/`, tested with node in
`tests/functions/`.

### One behaviour, headers decide the TTL

There are no path-based cache behaviours (`/assets/*`, `*.html`). The
deploy action sets `Cache-Control` on each object, and the cache policy
honours it. Build tools disagree on where assets go (`/assets`,
`/_next/static`, `/static`), but they agree on hashing names. See
[caching.md](caching.md).

### The build job has no credentials

`npm ci` runs every dependency's install script. The example workflow
builds in a job with `contents: read` only, then hands the output to a
deploy job that has `id-token: write` and installs nothing.

### Deploy role: five actions, three ARNs

The role lists one bucket, writes and deletes objects in it, and creates
and reads invalidations on one distribution. It cannot read the site
back, change any bucket or distribution setting, or touch IAM. There is
no `Resource: "*"`; the tests fail if one appears. Trust is
`StringEquals` on the audience and on exact subjects bound to a GitHub
environment, so environment protection rules gate every deploy.

### Versioning instead of a release history

The bucket is versioned and old versions expire after
`noncurrent_version_retention_days` (30). That covers an accidental
prune or a bad upload. The normal rollback is to re-run the deploy
workflow for an earlier commit: the build is reproducible and the
invalidation is the same.

### SSE-S3, not KMS

Origin access control can read SSE-KMS objects only with a key policy
grant, a customer-managed key adds $1/month and a KMS request for every
cache miss, and the files are served publicly anyway. Checkov and Trivy
findings for this are skipped with that reason.

### Certificate in us-east-1

CloudFront reads certificates only from us-east-1, so the module takes a
second provider, `aws.us_east_1`, even when the bucket is elsewhere.
Validation records and A/AAAA aliases go into the Route 53 zone you
give. Without `domain_names`, the distribution uses the default
`*.cloudfront.net` certificate and creates no DNS.

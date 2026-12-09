# static-site

A private S3 bucket and a CloudFront distribution in front of it, for a
single-page app or a static site generator's output. Applied once per
site by someone with admin rights; the deploy action only uploads files
and invalidates.

- a **private bucket**: all public access blocked, ACLs disabled, SSE-S3,
  TLS-only, **versioned** with old versions expiring after 30 days;
- **origin access control** (SigV4, always signed): the bucket policy
  allows `s3:GetObject` and `s3:ListBucket` to this distribution's ARN
  only, so a missing file is a 404, not a 403;
- a **CloudFront Function** on viewer request that rewrites paths:
  `spa` mode sends every extensionless path to `/index.html`, `static`
  mode maps `/about` and `/about/` to `/about/index.html`;
- a **cache policy** that honours each object's `Cache-Control` (which
  the deploy action sets), with gzip and Brotli and nothing in the cache
  key but the path;
- a **response headers policy**: HSTS, `X-Content-Type-Options`,
  `X-Frame-Options: DENY`, `Referrer-Policy`, and a CSP only if you give
  one;
- with `domain_names`: an **ACM certificate in us-east-1**, DNS
  validation and **A/AAAA alias records** in your Route 53 zone.

```hcl
provider "aws" {
  region = "eu-west-1"
}

provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}

module "site" {
  source = "github.com/jetonecloud/spa-cloudfront-deploy//terraform/modules/static-site?ref=v0.1.0"

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  name            = "web"
  mode            = "spa"
  domain_names    = ["app.example.com"]
  route53_zone_id = "Z0123456789ABCDEFGHIJ"
}
```

## Caveats

- **The rewrite decides on a file extension.** In `spa` mode a route
  with a dot in its last segment (`/users/jane.doe`) is treated as a
  file and gets S3's 404. See [docs/limitations.md](../../../docs/limitations.md).
- **No CSP by default.** A wrong one breaks the app, and the right one
  depends on what it loads. Set `content_security_policy` once you know.
- **`hsts_include_subdomains` is off.** Turning it on for an apex domain
  forces HTTPS on every subdomain, including ones this kit does not
  serve.
- **SSE-S3, not KMS.** A customer-managed key adds a monthly fee and a
  KMS request per cache miss, for files that are public at the edge.
- **One site per bucket, at the bucket root.** There is no key prefix.

<!-- BEGIN_TF_DOCS -->
## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| name | Short name for the site, used in resource names and the default bucket name. Lowercase letters, digits and hyphens, at most 24 characters. | `string` | n/a | yes |
| bucket\_name | Name of the S3 bucket that holds the site. Defaults to <name>-site-<account\_id>, which is unique per account. | `string` | `null` | no |
| content\_security\_policy | Content-Security-Policy header value, added to every response. Null adds none. | `string` | `null` | no |
| domain\_names | Custom hostnames. The first is the certificate's primary name. Empty means the site is served only on the \*.cloudfront.net hostname. | `list(string)` | `[]` | no |
| force\_destroy | Allow terraform destroy to delete the bucket while it still holds objects. | `bool` | `false` | no |
| hsts\_include\_subdomains | Add includeSubDomains to Strict-Transport-Security. | `bool` | `false` | no |
| hsts\_max\_age\_seconds | Strict-Transport-Security max-age. | `number` | `63072000` | no |
| log\_bucket\_domain\_name | Domain name of an S3 bucket for CloudFront standard access logs. The bucket must have ACLs enabled. Null turns logging off. | `string` | `null` | no |
| mode | "spa" (extensionless paths serve /index.html) or "static" (/about serves /about/index.html). | `string` | `"spa"` | no |
| noncurrent\_version\_retention\_days | Days to keep overwritten and deleted objects. | `number` | `30` | no |
| not\_found\_document | Object key served with status 404 when a file does not exist, for example "/404.html". | `string` | `null` | no |
| price\_class | CloudFront price class. | `string` | `"PriceClass_100"` | no |
| route53\_zone\_id | Route 53 hosted zone that holds every name in domain\_names. Required when domain\_names is not empty. | `string` | `null` | no |
| tags | Tags added to every resource that supports them. | `map(string)` | `{}` | no |
| web\_acl\_arn | ARN of a WAFv2 web ACL (scope CLOUDFRONT) to attach. | `string` | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| bucket\_arn | ARN of the site bucket. Pass to the deploy-role module. |
| bucket\_name | Name of the site bucket. The deploy action's bucket input. |
| distribution\_arn | CloudFront distribution ARN. Pass to the deploy-role module. |
| distribution\_domain\_name | The \*.cloudfront.net hostname. |
| distribution\_hosted\_zone\_id | Route 53 zone ID for alias records to this distribution. |
| distribution\_id | CloudFront distribution ID. The deploy action's distribution-id input. |
| url | HTTPS URL of the site. |
<!-- END_TF_DOCS -->

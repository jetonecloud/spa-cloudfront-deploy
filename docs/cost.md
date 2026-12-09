# Cost

Prices are us-east-1 list prices on CloudFront's pay-as-you-go plan at
the time of writing. Check the AWS pricing pages before you rely on
them.

## Fixed

| Item | Monthly |
|---|---|
| CloudFront distribution | $0 |
| ACM public certificate | $0 |
| Route 53 hosted zone (only if you create one for this) | $0.50 |
| S3 bucket | $0 |
| IAM role and OIDC provider | $0 |

## Per use

| Item | Price | Free each month |
|---|---|---|
| CloudFront data out (North America, Europe) | $0.085/GB | 1 TB |
| CloudFront HTTPS requests | $0.010 per 10,000 | 10 million |
| CloudFront Functions | $0.10 per million | 2 million |
| Invalidation paths | $0.005 per path | 1,000 (`/*` is one) |
| S3 storage | $0.023/GB-month | |
| S3 PUT (deploys) | $0.005 per 1,000 | |
| S3 GET (cache misses) | $0.0004 per 1,000 | |
| Route 53 alias queries to CloudFront | $0 | |

## Examples

**A marketing site**: 20,000 visits, 1 GB out, 400,000 requests, 30
deploys of 300 files. All inside the free tier except about $0.05 of S3
PUTs. With its own Route 53 zone: about **$0.55/month**.

**A busy app**: 3 TB out, 60 million requests. About $170 of data
transfer (2 TB above the free tier) and $50 of requests: about
**$220/month**. At that size, compare CloudFront's flat-rate plans and a
savings bundle.

## Off by default, and what they cost

| Setting | Adds |
|---|---|
| `web_acl_arn` (WAF) | $5/month per web ACL, $1/month per rule, $0.60 per million requests |
| `log_bucket_domain_name` | S3 storage for the logs |
| `price_class = "PriceClass_All"` | Higher per-GB prices in South America, Asia and Oceania |
| `prune = false` (default) | Old assets keep costing S3 storage, usually cents |
| `noncurrent_version_retention_days` | Old versions cost S3 storage for that many days |

# deploy-role

The IAM role GitHub Actions assumes through OIDC to publish a site. No
access keys exist anywhere.

**Who can assume it:** jobs in the repositories you list, and only when
the job declares `environment: production` (or whatever
`github_environment` is). The trust policy matches the token subject
`repo:<owner/repo>:environment:<name>` exactly, with `StringEquals`; no
wildcards, no branch patterns. Branch and reviewer rules belong on the
GitHub environment, where they gate every deploy.

**What it can do:** five actions on three ARNs, nothing on `*`.

| Action | Resource | Why |
|---|---|---|
| `s3:ListBucket` | the site bucket | `aws s3 sync` compares local and remote files |
| `s3:PutObject` | objects in the site bucket | upload |
| `s3:DeleteObject` | objects in the site bucket | prune files no longer in the build |
| `cloudfront:CreateInvalidation` | the distribution | invalidate after upload |
| `cloudfront:GetInvalidation` | the distribution | wait for it to finish |

It cannot read the site back, change the bucket policy, versioning or
lifecycle, touch the distribution's configuration, or reach any other
bucket or distribution. `terraform test` fails if any of that changes.

```hcl
module "deploy_role" {
  source = "github.com/jetonecloud/spa-cloudfront-deploy//terraform/modules/deploy-role?ref=v0.1.0"

  name                = "web-deploy"
  bucket_arn          = module.site.bucket_arn
  distribution_arn    = module.site.distribution_arn
  github_repositories = ["acme/web"]
}
```

An account can hold only one GitHub OIDC provider. If one exists, set
`create_github_oidc_provider = false` and pass `github_oidc_provider_arn`.

## Caveats

- **DeleteObject can empty the live site.** The role needs it to prune.
  Versioning on the bucket is what makes that recoverable for
  `noncurrent_version_retention_days`.
- **Anyone who can run a job in the environment can deploy.** Protect
  the environment: required reviewers, or deployment branches limited to
  `main`.

<!-- BEGIN_TF_DOCS -->
## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| bucket\_arn | ARN of the site bucket (static-site's bucket\_arn). | `string` | n/a | yes |
| distribution\_arn | ARN of the CloudFront distribution (static-site's distribution\_arn). | `string` | n/a | yes |
| github\_repositories | GitHub repositories allowed to deploy, as owner/repo. | `list(string)` | n/a | yes |
| name | Name of the IAM role. Usually <site>-deploy. | `string` | n/a | yes |
| create\_github\_oidc\_provider | Create the GitHub OIDC identity provider. | `bool` | `true` | no |
| github\_environment | GitHub environment the deploy job must declare. | `string` | `"production"` | no |
| github\_oidc\_provider\_arn | ARN of an existing token.actions.githubusercontent.com OIDC provider. | `string` | `null` | no |
| max\_session\_duration | Maximum session length in seconds. | `number` | `3600` | no |
| permissions\_boundary\_arn | Permissions boundary to attach to the role. | `string` | `null` | no |
| tags | Tags added to every resource that supports them. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| github\_oidc\_provider\_arn | ARN of the GitHub OIDC provider the role trusts. |
| oidc\_subjects | The exact token subjects the role trusts. |
| role\_arn | ARN of the deploy role. The deploy action's role-arn input. |
| role\_name | Name of the deploy role. |
<!-- END_TF_DOCS -->

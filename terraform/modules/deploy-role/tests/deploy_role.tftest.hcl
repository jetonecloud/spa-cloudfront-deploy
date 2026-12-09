# Run with: cd terraform/modules/deploy-role && terraform test
#
# No AWS credentials needed: the provider is mocked. These assert what
# the README promises about the role: who can assume it, and that it can
# touch one bucket and one distribution and nothing else.

mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
  mock_resource "aws_iam_openid_connect_provider" {
    defaults = { arn = "arn:aws:iam::111111111111:oidc-provider/token.actions.githubusercontent.com" }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::111111111111:role/web-deploy" }
  }
}

variables {
  name                = "web-deploy"
  bucket_arn          = "arn:aws:s3:::web-site-111111111111"
  distribution_arn    = "arn:aws:cloudfront::111111111111:distribution/E2EXAMPLE12345"
  github_repositories = ["acme/web", "acme/marketing"]
}

run "trust_is_exact" {
  command = plan

  assert {
    condition = toset(output.oidc_subjects) == toset([
      "repo:acme/web:environment:production",
      "repo:acme/marketing:environment:production",
    ])
    error_message = "The role must trust exactly repo:<owner/repo>:environment:production."
  }

  assert {
    condition = alltrue(flatten([
      for s in data.aws_iam_policy_document.trust.statement : [
        for c in s.condition : c.test == "StringEquals"
      ]
    ]))
    error_message = "Every trust condition must be StringEquals; StringLike would allow wildcards."
  }

  assert {
    condition = anytrue(flatten([
      for s in data.aws_iam_policy_document.trust.statement : [
        for c in s.condition : c.variable == "token.actions.githubusercontent.com:aud" && toset(c.values) == toset(["sts.amazonaws.com"])
      ]
    ]))
    error_message = "The audience must be pinned to sts.amazonaws.com."
  }

  assert {
    condition = alltrue([
      for s in output.oidc_subjects : !strcontains(s, "*")
    ])
    error_message = "No subject may contain a wildcard."
  }
}

run "permissions_are_scoped" {
  command = plan

  assert {
    condition = alltrue(flatten([
      for s in data.aws_iam_policy_document.deploy.statement : [
        for r in s.resources : r != "*"
      ]
    ]))
    error_message = "The deploy policy must not grant anything on \"*\"."
  }

  assert {
    condition = toset(flatten([
      for s in data.aws_iam_policy_document.deploy.statement : s.actions
      ])) == toset([
      "s3:ListBucket",
      "s3:PutObject",
      "s3:DeleteObject",
      "cloudfront:CreateInvalidation",
      "cloudfront:GetInvalidation",
    ])
    error_message = "The deploy role has exactly five actions. A new one needs a test change and a reason."
  }

  assert {
    condition = toset(flatten([
      for s in data.aws_iam_policy_document.deploy.statement : s.resources
      ])) == toset([
      "arn:aws:s3:::web-site-111111111111",
      "arn:aws:s3:::web-site-111111111111/*",
      "arn:aws:cloudfront::111111111111:distribution/E2EXAMPLE12345",
    ])
    error_message = "The deploy role may touch the site bucket, its objects and the distribution, nothing else."
  }

  assert {
    condition = alltrue([
      for s in data.aws_iam_policy_document.deploy.statement : s.effect == "Allow" && length(coalesce(s.not_actions, [])) == 0 && length(coalesce(s.not_resources, [])) == 0
    ])
    error_message = "No NotAction or NotResource: they grant everything not listed."
  }
}

run "existing_oidc_provider" {
  command = plan

  variables {
    create_github_oidc_provider = false
    github_oidc_provider_arn    = "arn:aws:iam::111111111111:oidc-provider/token.actions.githubusercontent.com"
  }

  assert {
    condition     = length(aws_iam_openid_connect_provider.github) == 0
    error_message = "No provider is created when one is passed in."
  }

  assert {
    condition     = output.github_oidc_provider_arn == "arn:aws:iam::111111111111:oidc-provider/token.actions.githubusercontent.com"
    error_message = "The passed-in provider ARN must be trusted."
  }
}

run "missing_oidc_provider_is_refused" {
  command = plan

  variables {
    create_github_oidc_provider = false
  }

  expect_failures = [data.aws_iam_policy_document.trust]
}

run "wildcard_repository_is_refused" {
  command = plan

  variables {
    github_repositories = ["acme/*"]
  }

  expect_failures = [var.github_repositories]
}

run "object_arn_as_bucket_is_refused" {
  command = plan

  variables {
    bucket_arn = "arn:aws:s3:::web-site-111111111111/*"
  }

  expect_failures = [var.bucket_arn]
}

# Run with: cd terraform/examples/spa && terraform test
#
# Wires the two modules together against mocked providers and checks the
# deploy role is scoped to exactly the bucket and distribution the site
# module created.

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = { account_id = "111111111111" }
  }
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
  mock_resource "aws_s3_bucket" {
    defaults = {
      arn                         = "arn:aws:s3:::web-site-111111111111"
      bucket_regional_domain_name = "web-site-111111111111.s3.eu-west-1.amazonaws.com"
    }
  }
  mock_resource "aws_cloudfront_distribution" {
    defaults = {
      id             = "E2EXAMPLE12345"
      arn            = "arn:aws:cloudfront::111111111111:distribution/E2EXAMPLE12345"
      domain_name    = "d111111abcdef8.cloudfront.net"
      hosted_zone_id = "Z2FDTNDATAQYW2"
    }
  }
  mock_resource "aws_cloudfront_function" {
    defaults = { arn = "arn:aws:cloudfront::111111111111:function/web-spa-rewrite" }
  }
  mock_resource "aws_iam_openid_connect_provider" {
    defaults = { arn = "arn:aws:iam::111111111111:oidc-provider/token.actions.githubusercontent.com" }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::111111111111:role/web-deploy" }
  }
}

mock_provider "aws" {
  alias = "us_east_1"
}

variables {
  github_repositories = ["acme/web"]
}

run "wired_together" {
  command = apply

  assert {
    condition = output.github_environment_variables == {
      SITE_ROLE_ARN        = "arn:aws:iam::111111111111:role/web-deploy"
      SITE_AWS_REGION      = "eu-west-1"
      SITE_BUCKET          = module.site.bucket_name
      SITE_DISTRIBUTION_ID = "E2EXAMPLE12345"
    }
    error_message = "The example must output everything the deploy workflow needs."
  }

  assert {
    condition     = output.url == "https://d111111abcdef8.cloudfront.net"
    error_message = "Without domain_names the site is on its CloudFront hostname."
  }

  assert {
    condition     = toset(module.deploy_role.oidc_subjects) == toset(["repo:acme/web:environment:production"])
    error_message = "The example trusts the production environment of the listed repository only."
  }
}

# Run with: cd terraform/modules/static-site && terraform test
#
# No AWS credentials needed: both providers are mocked. These assert the
# claims the README makes: the bucket is private and readable only by
# this distribution, HTTP is redirected, the right rewrite function is
# attached, and a custom domain gets a us-east-1 certificate and DNS.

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
      arn            = "arn:aws:cloudfront::111111111111:distribution/E2EXAMPLE12345"
      domain_name    = "d111111abcdef8.cloudfront.net"
      hosted_zone_id = "Z2FDTNDATAQYW2"
    }
  }
  mock_resource "aws_cloudfront_function" {
    defaults = { arn = "arn:aws:cloudfront::111111111111:function/web-spa-rewrite" }
  }
}

mock_provider "aws" {
  alias = "us_east_1"

  mock_resource "aws_acm_certificate" {
    defaults = {
      arn = "arn:aws:acm:us-east-1:111111111111:certificate/00000000-0000-0000-0000-000000000000"
      domain_validation_options = [
        {
          domain_name           = "example.com"
          resource_record_name  = "_a.example.com."
          resource_record_type  = "CNAME"
          resource_record_value = "_a.acm-validations.aws."
        },
        {
          domain_name           = "www.example.com"
          resource_record_name  = "_b.www.example.com."
          resource_record_type  = "CNAME"
          resource_record_value = "_b.acm-validations.aws."
        },
      ]
    }
  }
  mock_resource "aws_acm_certificate_validation" {
    defaults = {
      certificate_arn = "arn:aws:acm:us-east-1:111111111111:certificate/00000000-0000-0000-0000-000000000000"
    }
  }
}

variables {
  name = "web"
}

run "bucket_is_private_and_versioned" {
  command = apply

  assert {
    condition     = aws_s3_bucket.site.bucket == "web-site-111111111111"
    error_message = "The default bucket name must be <name>-site-<account_id>."
  }

  assert {
    condition = alltrue([
      aws_s3_bucket_public_access_block.site.block_public_acls,
      aws_s3_bucket_public_access_block.site.block_public_policy,
      aws_s3_bucket_public_access_block.site.ignore_public_acls,
      aws_s3_bucket_public_access_block.site.restrict_public_buckets,
    ])
    error_message = "All four public access blocks must be on."
  }

  assert {
    condition     = one(aws_s3_bucket_ownership_controls.site.rule).object_ownership == "BucketOwnerEnforced"
    error_message = "ACLs must be disabled on the site bucket."
  }

  assert {
    condition     = one(aws_s3_bucket_versioning.site.versioning_configuration).status == "Enabled"
    error_message = "Versioning must be on so a bad deploy can be undone."
  }

  assert {
    condition     = one(one(aws_s3_bucket_lifecycle_configuration.site.rule).noncurrent_version_expiration).noncurrent_days == 30
    error_message = "Old versions must expire, after 30 days by default."
  }

  assert {
    condition     = aws_s3_bucket.site.force_destroy == false
    error_message = "force_destroy must be off by default."
  }
}

run "only_this_distribution_reads_the_bucket" {
  command = plan

  override_data {
    target = data.aws_iam_policy_document.bucket
    values = { json = "{}" }
  }

  assert {
    condition = alltrue([
      for s in data.aws_iam_policy_document.bucket.statement :
      s.effect == "Deny" || anytrue([
        for c in s.condition : c.test == "StringEquals" && c.variable == "AWS:SourceArn"
      ])
    ])
    error_message = "Every Allow in the bucket policy must be bound to this distribution's ARN."
  }

  assert {
    condition = alltrue(flatten([
      for s in data.aws_iam_policy_document.bucket.statement : [
        for p in s.principals : p.type == "*" ? s.effect == "Deny" : p.identifiers == toset(["cloudfront.amazonaws.com"])
      ]
    ]))
    error_message = "Only the CloudFront service principal may be allowed; \"*\" only in Deny."
  }

  assert {
    condition = anytrue([
      for s in data.aws_iam_policy_document.bucket.statement :
      s.effect == "Deny" && anytrue([for c in s.condition : c.variable == "aws:SecureTransport" && c.values == tolist(["false"])])
    ])
    error_message = "The bucket must deny non-TLS requests."
  }
}

run "distribution_defaults" {
  command = apply

  assert {
    condition     = one(aws_cloudfront_distribution.site.default_cache_behavior).viewer_protocol_policy == "redirect-to-https"
    error_message = "HTTP must redirect to HTTPS."
  }

  assert {
    condition     = toset(one(aws_cloudfront_distribution.site.default_cache_behavior).allowed_methods) == toset(["GET", "HEAD"])
    error_message = "A static site accepts GET and HEAD only."
  }

  assert {
    condition     = aws_cloudfront_function.rewrite.code == file("${path.module}/functions/spa.js")
    error_message = "mode = spa must attach functions/spa.js."
  }

  assert {
    condition     = one(one(aws_cloudfront_distribution.site.default_cache_behavior).function_association).event_type == "viewer-request"
    error_message = "The rewrite must run on viewer request, before the cache."
  }

  assert {
    condition     = aws_cloudfront_origin_access_control.site.signing_behavior == "always"
    error_message = "Every origin request must be signed."
  }

  assert {
    condition     = one(aws_cloudfront_distribution.site.viewer_certificate).cloudfront_default_certificate
    error_message = "Without domain_names the default *.cloudfront.net certificate is used."
  }

  assert {
    condition     = length(aws_acm_certificate.site) == 0 && length(aws_route53_record.alias) == 0
    error_message = "No certificate or DNS records without domain_names."
  }

  assert {
    condition     = output.url == "https://d111111abcdef8.cloudfront.net"
    error_message = "Without domain_names the URL is the CloudFront hostname."
  }

  assert {
    condition     = length(aws_cloudfront_distribution.site.custom_error_response) == 0
    error_message = "No custom error page unless not_found_document is set."
  }

  assert {
    condition     = length(one(aws_cloudfront_response_headers_policy.site.security_headers_config).content_security_policy) == 0
    error_message = "No CSP is guessed by default."
  }
}

run "static_mode_and_not_found_page" {
  command = apply

  variables {
    mode               = "static"
    not_found_document = "/404.html"
  }

  assert {
    condition     = aws_cloudfront_function.rewrite.code == file("${path.module}/functions/static.js")
    error_message = "mode = static must attach functions/static.js."
  }

  assert {
    condition = anytrue([
      for r in aws_cloudfront_distribution.site.custom_error_response :
      r.error_code == 404 && r.response_code == 404 && r.response_page_path == "/404.html"
    ])
    error_message = "not_found_document must be served with status 404, not 200."
  }
}

run "csp_when_given" {
  command = apply

  variables {
    content_security_policy = "default-src 'self'"
  }

  assert {
    condition     = one(one(aws_cloudfront_response_headers_policy.site.security_headers_config).content_security_policy).content_security_policy == "default-src 'self'"
    error_message = "content_security_policy must be sent as given."
  }
}

run "custom_domain" {
  command = apply

  variables {
    domain_names    = ["example.com", "www.example.com"]
    route53_zone_id = "Z0123456789ABCDEFGHIJ"
  }

  assert {
    condition     = aws_acm_certificate.site[0].domain_name == "example.com" && toset(aws_acm_certificate.site[0].subject_alternative_names) == toset(["www.example.com"])
    error_message = "The first domain name is the certificate's primary name, the rest are SANs."
  }

  assert {
    condition     = one(aws_cloudfront_distribution.site.viewer_certificate).minimum_protocol_version == "TLSv1.2_2021"
    error_message = "A custom domain must require TLS 1.2 or newer."
  }

  assert {
    condition     = one(aws_cloudfront_distribution.site.viewer_certificate).ssl_support_method == "sni-only"
    error_message = "SNI only: a dedicated IP certificate costs $600/month."
  }

  assert {
    condition     = toset(keys(aws_route53_record.alias)) == toset(["example.com/A", "example.com/AAAA", "www.example.com/A", "www.example.com/AAAA"])
    error_message = "Each hostname needs an A and an AAAA alias."
  }

  assert {
    condition     = aws_route53_record.validation["www.example.com"].name == "_b.www.example.com."
    error_message = "Each hostname's validation record must come from its own validation option."
  }

  assert {
    condition     = output.url == "https://example.com"
    error_message = "With domain_names the URL is the first hostname."
  }
}

run "domain_without_zone_is_refused" {
  command = plan

  variables {
    domain_names = ["example.com"]
  }

  expect_failures = [aws_acm_certificate.site]
}

run "invalid_mode_is_refused" {
  command = plan

  variables {
    mode = "ssr"
  }

  expect_failures = [var.mode]
}

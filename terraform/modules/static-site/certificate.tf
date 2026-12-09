# -----------------------------------------------------------------------------
# Certificate and DNS, only when domain_names is set. The certificate must
# live in us-east-1 for CloudFront, whatever region the bucket is in.
# -----------------------------------------------------------------------------

resource "aws_acm_certificate" "site" {
  count    = local.has_domain ? 1 : 0
  provider = aws.us_east_1

  domain_name               = var.domain_names[0]
  subject_alternative_names = slice(var.domain_names, 1, length(var.domain_names))
  validation_method         = "DNS"
  tags                      = local.tags

  lifecycle {
    create_before_destroy = true

    precondition {
      condition     = var.route53_zone_id != null
      error_message = "route53_zone_id is required when domain_names is set."
    }
  }
}

# Keyed by hostname, which is known at plan time. A wildcard and its apex
# share one validation record, so allow_overwrite lets both entries
# converge on it.
resource "aws_route53_record" "validation" {
  for_each = toset(local.has_domain ? var.domain_names : [])

  zone_id         = var.route53_zone_id
  allow_overwrite = true
  ttl             = 300
  name            = one([for o in aws_acm_certificate.site[0].domain_validation_options : o.resource_record_name if o.domain_name == each.key])
  type            = one([for o in aws_acm_certificate.site[0].domain_validation_options : o.resource_record_type if o.domain_name == each.key])
  records         = [one([for o in aws_acm_certificate.site[0].domain_validation_options : o.resource_record_value if o.domain_name == each.key])]
}

resource "aws_acm_certificate_validation" "site" {
  count    = local.has_domain ? 1 : 0
  provider = aws.us_east_1

  certificate_arn         = aws_acm_certificate.site[0].arn
  validation_record_fqdns = [for r in aws_route53_record.validation : r.fqdn]
}

locals {
  # One A and one AAAA alias per hostname.
  alias_records = {
    for pair in setproduct(local.has_domain ? var.domain_names : [], ["A", "AAAA"]) :
    "${pair[0]}/${pair[1]}" => { name = pair[0], type = pair[1] }
  }
}

resource "aws_route53_record" "alias" {
  for_each = local.alias_records

  zone_id = var.route53_zone_id
  name    = each.value.name
  type    = each.value.type

  alias {
    name                   = aws_cloudfront_distribution.site.domain_name
    zone_id                = aws_cloudfront_distribution.site.hosted_zone_id
    evaluate_target_health = false
  }
}

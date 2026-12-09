variable "name" {
  description = "Short name for the site, used in resource names and the default bucket name. Lowercase letters, digits and hyphens, at most 24 characters."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,22}[a-z0-9]$", var.name))
    error_message = "name must be 2-24 characters of lowercase letters, digits and hyphens, and must not start or end with a hyphen."
  }
}

variable "bucket_name" {
  description = "Name of the S3 bucket that holds the site. Defaults to <name>-site-<account_id>, which is unique per account. The bucket is private either way; only this distribution can read it."
  type        = string
  default     = null
}

variable "mode" {
  description = "\"spa\": any path whose last segment has no file extension is served /index.html, so client-side routes work on reload. \"static\": /about and /about/ are served /about/index.html, for static site generators (Hugo, Astro, Jekyll, Next export)."
  type        = string
  default     = "spa"

  validation {
    condition     = contains(["spa", "static"], var.mode)
    error_message = "mode must be \"spa\" or \"static\"."
  }
}

variable "domain_names" {
  description = "Custom hostnames, for example [\"example.com\", \"www.example.com\"]. The first is the certificate's primary name. Empty means the site is served only on the *.cloudfront.net hostname."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for d in var.domain_names : can(regex("^[a-z0-9*][a-z0-9.-]*[a-z0-9]$", d))])
    error_message = "domain_names must be lowercase hostnames without a scheme or trailing dot."
  }
}

variable "route53_zone_id" {
  description = "Route 53 hosted zone that holds every name in domain_names. Used for ACM DNS validation and the A/AAAA alias records. Required when domain_names is not empty."
  type        = string
  default     = null
}

variable "not_found_document" {
  description = "Object key served with status 404 when a file does not exist, for example \"/404.html\". Null means CloudFront passes through S3's own 404. In spa mode this only applies to paths with a file extension; routes without one always get /index.html."
  type        = string
  default     = null

  validation {
    condition     = var.not_found_document == null || startswith(coalesce(var.not_found_document, "/"), "/")
    error_message = "not_found_document must start with /."
  }
}

variable "price_class" {
  description = "CloudFront price class. PriceClass_100 (North America, Europe, Israel) is the cheapest; PriceClass_All adds every edge location at a higher per-GB price."
  type        = string
  default     = "PriceClass_100"

  validation {
    condition     = contains(["PriceClass_100", "PriceClass_200", "PriceClass_All"], var.price_class)
    error_message = "price_class must be PriceClass_100, PriceClass_200 or PriceClass_All."
  }
}

variable "content_security_policy" {
  description = "Content-Security-Policy header value, added to every response. Null adds none: a correct CSP depends on your app's scripts, fonts and APIs, so it is not guessed here. Start with Content-Security-Policy-Report-Only in your app if unsure."
  type        = string
  default     = null
}

variable "hsts_max_age_seconds" {
  description = "Strict-Transport-Security max-age. Two years by default. Browsers will refuse plain HTTP to these hostnames for this long."
  type        = number
  default     = 63072000
}

variable "hsts_include_subdomains" {
  description = "Add includeSubDomains to Strict-Transport-Security. Off by default: on an apex domain it forces HTTPS on every subdomain you have, including ones this kit does not serve."
  type        = bool
  default     = false
}

variable "web_acl_arn" {
  description = "ARN of a WAFv2 web ACL (scope CLOUDFRONT, in us-east-1) to attach. Null attaches none. A web ACL costs $5/month plus $1 per rule and $0.60 per million requests."
  type        = string
  default     = null
}

variable "log_bucket_domain_name" {
  description = "Domain name of an S3 bucket for CloudFront standard access logs, for example \"my-logs.s3.amazonaws.com\". The bucket must have ACLs enabled. Null turns logging off."
  type        = string
  default     = null
}

variable "noncurrent_version_retention_days" {
  description = "Days to keep overwritten and deleted objects. Versioning is on so a bad deploy can be undone from S3; this bounds what old versions cost."
  type        = number
  default     = 30

  validation {
    condition     = var.noncurrent_version_retention_days >= 1
    error_message = "noncurrent_version_retention_days must be at least 1."
  }
}

variable "force_destroy" {
  description = "Allow terraform destroy to delete the bucket while it still holds objects. Off by default so a destroy cannot silently wipe the site."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags added to every resource that supports them."
  type        = map(string)
  default     = {}
}

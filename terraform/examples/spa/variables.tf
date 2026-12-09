variable "region" {
  description = "Region for the site bucket. CloudFront itself is global."
  type        = string
  default     = "eu-west-1"
}

variable "name" {
  description = "Short name for the site."
  type        = string
  default     = "web"
}

variable "mode" {
  description = "\"spa\" for a single-page app, \"static\" for a static site generator."
  type        = string
  default     = "spa"
}

variable "domain_names" {
  description = "Custom hostnames, all in route53_zone_id. Empty serves the site on its *.cloudfront.net hostname only."
  type        = list(string)
  default     = []
}

variable "route53_zone_id" {
  description = "Hosted zone for domain_names."
  type        = string
  default     = null
}

variable "github_repositories" {
  description = "Repositories allowed to deploy the site, as owner/repo."
  type        = list(string)
}

variable "create_github_oidc_provider" {
  description = "Create the GitHub OIDC provider. Set false if the account already has one, and set github_oidc_provider_arn."
  type        = bool
  default     = true
}

variable "github_oidc_provider_arn" {
  description = "Existing GitHub OIDC provider ARN, when create_github_oidc_provider is false."
  type        = string
  default     = null
}

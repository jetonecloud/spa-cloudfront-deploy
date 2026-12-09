output "url" {
  description = "HTTPS URL of the site."
  value       = module.site.url
}

output "github_environment_variables" {
  description = "Variables to set on the repository's production environment. None of them is a secret."
  value = {
    SITE_ROLE_ARN        = module.deploy_role.role_arn
    SITE_AWS_REGION      = var.region
    SITE_BUCKET          = module.site.bucket_name
    SITE_DISTRIBUTION_ID = module.site.distribution_id
  }
}

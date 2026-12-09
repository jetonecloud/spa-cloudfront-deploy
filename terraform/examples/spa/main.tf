module "site" {
  source = "../../modules/static-site"

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  name            = var.name
  mode            = var.mode
  domain_names    = var.domain_names
  route53_zone_id = var.route53_zone_id
}

module "deploy_role" {
  source = "../../modules/deploy-role"

  name                        = "${var.name}-deploy"
  bucket_arn                  = module.site.bucket_arn
  distribution_arn            = module.site.distribution_arn
  github_repositories         = var.github_repositories
  create_github_oidc_provider = var.create_github_oidc_provider
  github_oidc_provider_arn    = var.github_oidc_provider_arn
}

output "bucket_name" {
  description = "Name of the site bucket. The deploy action's bucket input."
  value       = aws_s3_bucket.site.id
}

output "bucket_arn" {
  description = "ARN of the site bucket. Pass to the deploy-role module."
  value       = aws_s3_bucket.site.arn
}

output "distribution_id" {
  description = "CloudFront distribution ID. The deploy action's distribution-id input."
  value       = aws_cloudfront_distribution.site.id
}

output "distribution_arn" {
  description = "CloudFront distribution ARN. Pass to the deploy-role module."
  value       = aws_cloudfront_distribution.site.arn
}

output "distribution_domain_name" {
  description = "The *.cloudfront.net hostname. Works before DNS for domain_names is in place."
  value       = aws_cloudfront_distribution.site.domain_name
}

output "distribution_hosted_zone_id" {
  description = "Route 53 zone ID for alias records to this distribution, if you manage DNS outside this module."
  value       = aws_cloudfront_distribution.site.hosted_zone_id
}

output "url" {
  description = "HTTPS URL of the site: the first of domain_names, or the CloudFront hostname."
  value       = "https://${local.has_domain ? var.domain_names[0] : aws_cloudfront_distribution.site.domain_name}"
}

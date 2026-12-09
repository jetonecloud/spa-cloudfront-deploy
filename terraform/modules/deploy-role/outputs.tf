output "role_arn" {
  description = "ARN of the deploy role. The deploy action's role-arn input; store it as a GitHub environment variable, it is not a secret."
  value       = aws_iam_role.deploy.arn
}

output "role_name" {
  description = "Name of the deploy role."
  value       = aws_iam_role.deploy.name
}

output "oidc_subjects" {
  description = "The exact token subjects the role trusts. A job whose subject is not listed here cannot assume it."
  value       = local.oidc_subjects
}

output "github_oidc_provider_arn" {
  description = "ARN of the GitHub OIDC provider the role trusts, created here or passed in."
  value       = local.oidc_provider_arn
}

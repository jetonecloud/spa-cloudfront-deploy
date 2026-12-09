variable "name" {
  description = "Name of the IAM role. Usually <site>-deploy."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9+=,.@_-]{1,64}$", var.name))
    error_message = "name must be a valid IAM role name of at most 64 characters."
  }
}

variable "bucket_arn" {
  description = "ARN of the site bucket (static-site's bucket_arn). The role can list it and write and delete objects in it, nothing else in S3."
  type        = string

  validation {
    condition     = can(regex("^arn:aws[a-z-]*:s3:::[a-z0-9][a-z0-9.-]+$", var.bucket_arn))
    error_message = "bucket_arn must be a bucket ARN, without a /* suffix."
  }
}

variable "distribution_arn" {
  description = "ARN of the CloudFront distribution (static-site's distribution_arn). The role can create and read invalidations on it, nothing else in CloudFront."
  type        = string

  validation {
    condition     = can(regex("^arn:aws[a-z-]*:cloudfront::[0-9]{12}:distribution/[A-Z0-9]+$", var.distribution_arn))
    error_message = "distribution_arn must be a CloudFront distribution ARN."
  }
}

variable "github_repositories" {
  description = "GitHub repositories allowed to deploy, as owner/repo. Each one is trusted only for jobs that run in github_environment."
  type        = list(string)

  validation {
    condition     = length(var.github_repositories) > 0
    error_message = "github_repositories must list at least one repository."
  }

  validation {
    condition     = alltrue([for r in var.github_repositories : can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", r))])
    error_message = "Each entry must be owner/repo, with no wildcards."
  }
}

variable "github_environment" {
  description = "GitHub environment the deploy job must declare. The role trusts the token subject repo:<owner/repo>:environment:<this>, so protection rules on the environment (required reviewers, allowed branches) gate every deploy."
  type        = string
  default     = "production"

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+$", var.github_environment))
    error_message = "github_environment must be a plain environment name, with no wildcards."
  }
}

variable "create_github_oidc_provider" {
  description = "Create the GitHub OIDC identity provider. An account can have only one per URL: set false and pass github_oidc_provider_arn if it already exists."
  type        = bool
  default     = true
}

variable "github_oidc_provider_arn" {
  description = "ARN of an existing token.actions.githubusercontent.com OIDC provider. Used when create_github_oidc_provider is false."
  type        = string
  default     = null
}

variable "max_session_duration" {
  description = "Maximum session length in seconds. The default hour is longer than any upload plus invalidation wait should need."
  type        = number
  default     = 3600
}

variable "permissions_boundary_arn" {
  description = "Permissions boundary to attach to the role, if your organisation requires one."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags added to every resource that supports them."
  type        = map(string)
  default     = {}
}

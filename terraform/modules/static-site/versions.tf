terraform {
  # 1.7.0 for mock_provider in terraform test. Also satisfied by OpenTofu
  # 1.7+.
  required_version = ">= 1.7.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0.0, < 7.0.0"

      # CloudFront only accepts ACM certificates from us-east-1. Pass the
      # same provider twice if your default region is already us-east-1.
      configuration_aliases = [aws.us_east_1]
    }
  }
}

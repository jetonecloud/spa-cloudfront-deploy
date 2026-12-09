## What this changes

<!-- One or two sentences. The "why" matters more than the "what". -->

## Why

<!-- For an IAM, S3 or CloudFront change, link the AWS documentation
page. Caching behaviour in particular is easy to get wrong from memory. -->

## Checklist

- [ ] The deploy role gains no action and no resource (or the test's
      exact list is updated with a reason)
- [ ] The deploy role still trusts exact OIDC subjects, no wildcards
- [ ] The bucket is still readable only by its own distribution
- [ ] No new fixed monthly cost on by default; if there is one, it is
      stated in the variable description and `docs/cost.md`
- [ ] Action inputs reach the shell through `env:`, never `${{ }}` inside `run:`
- [ ] Any new `.trivyignore` entry or Checkov skip carries its reason
- [ ] Docs updated in this PR
- [ ] A `terraform test`, function test or script test covers it

## What I tested

- [ ] `make check`
- [ ] `make lint`
- [ ] Deployed a real site — which framework and mode:

# Limitations

What this kit cannot do, mostly because S3 or CloudFront cannot. Each
comes with the workaround.

## Routing

1. **The `spa` rewrite decides on a dot.** A route whose last segment
   contains a dot (`/users/jane.doe`, `/v/1.2`) looks like a file, is
   passed to S3, and gets a 404. A dot in an earlier segment is fine.
   *Workaround:* avoid dots in the last segment of client routes, or edit
   `functions/spa.js` to treat your route prefix as a route.

2. **No redirects file.** There is no `_redirects` or `vercel.json`
   equivalent. *Workaround:* add the redirects to the CloudFront Function
   (return a `301` response instead of the request), and a test for them
   in `tests/functions/`.

3. **One site per bucket, served from the bucket root.** No key prefix,
   no several sites in one bucket. *Workaround:* one `static-site` module
   per site; they cost nothing while idle.

4. **`/.well-known/` is never rewritten in `spa` mode**, so files there
   must exist in the build.

## Deploys

5. **A deploy is not atomic.** Between the HTML upload and the end of the
   invalidation (usually under two minutes) some edges serve the old HTML
   and some the new. Both work, because old assets stay unless `prune` is
   on.

6. **`prune` can break open tabs.** A tab running the previous build may
   lazy-load a chunk that prune deleted. It is off by default; old assets
   cost $0.023 per GB-month. *Workaround:* leave it off, or prune only
   occasionally.

7. **Unhashed files outside `revalidate-patterns` are cached for a
   year**, in browsers as well as at the edge, and an invalidation does
   not reach browsers. See [caching.md](caching.md).

8. **Every file is uploaded on every deploy.** `aws s3 sync` compares
   size and timestamp, and a CI checkout has fresh timestamps. PUTs cost
   $0.005 per 1,000, so this only matters for sites with tens of
   thousands of files, where it also takes minutes.

9. **Content-Type is guessed from the file extension** by the AWS CLI. An
   unusual extension can be uploaded as `binary/octet-stream`.
   *Workaround:* a standard extension, or an extra `aws s3 cp
   --content-type` step after the action.

10. **Rollback is a redeploy.** Re-run the workflow for an earlier commit.
    Old object versions are kept for 30 days for recovery by hand, but
    the kit has no "restore version N" command.

11. **No deploys from fork pull requests.** GitHub gives them no OIDC
    token and no environment. That is intended.

## CloudFront

12. **Without a custom domain, the minimum TLS version is TLSv1.** That
    is CloudFront's default certificate and cannot be changed. With
    `domain_names` it is TLSv1.2_2021.

13. **No origin failover or cross-region replication.** S3 is designed
    for 99.99% availability, and the site can be rebuilt and redeployed
    from CI. The Checkov findings are skipped with this reason.

14. **No WAF by default.** A web ACL costs $5+/month plus rules, for a
    site with no server-side code. Attach one with `web_acl_arn`.

15. **No Content-Security-Policy by default.** The right policy depends on
    your app. Set `content_security_policy` once you have tested it.

16. **Standard (legacy) access logs only**, and only to a bucket with
    ACLs enabled. CloudFront's newer log delivery through CloudWatch is
    not wired up.

17. **Certificate and distribution changes are slow.** A distribution
    update takes several minutes to deploy; a new certificate waits for
    DNS validation. Neither affects content deploys.

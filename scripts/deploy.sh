#!/usr/bin/env bash
# Publish a built site to S3 and invalidate CloudFront.
#
# Order matters, so a visitor never gets HTML that points at a file that
# is not there yet:
#
#   1. upload everything except the "revalidate" files (hashed assets),
#      with a long, immutable Cache-Control;
#   2. upload the revalidate files (HTML, manifest, robots.txt...), with a
#      Cache-Control that makes browsers check back every time;
#   3. optionally delete objects that are no longer in the build;
#   4. invalidate CloudFront, and optionally wait for it.
#
# Configuration comes from the environment only. The composite action maps
# its inputs here through env:, never by substitution into a script.
#
#   SOURCE_DIR            required  the build output, e.g. dist
#   BUCKET                required  site bucket name
#   DISTRIBUTION_ID       required  CloudFront distribution ID
#   ASSET_CACHE_CONTROL   default   public, max-age=31536000, immutable
#   HTML_CACHE_CONTROL    default   public, max-age=0, s-maxage=86400, must-revalidate
#   REVALIDATE_PATTERNS   default   see below; space-separated aws s3 filter patterns
#   PRUNE                 default   false
#   INVALIDATION_PATHS    default   /*   (space-separated)
#   WAIT                  default   true
#   DRY_RUN               default   false (sync --dryrun, no invalidation)
#   REQUIRE_INDEX         default   true  (refuse a SOURCE_DIR without index.html)
set -euo pipefail

# The patterns are aws s3 filters, not shell globs: keep the shell from
# expanding them against the working directory.
set -f

die() { echo "deploy: $*" >&2; exit 1; }

bool() {
  case "$2" in
    true | false) ;;
    *) die "$1 must be true or false, got '$2'" ;;
  esac
}

: "${SOURCE_DIR:?SOURCE_DIR is required}"
: "${BUCKET:?BUCKET is required}"
: "${DISTRIBUTION_ID:?DISTRIBUTION_ID is required}"

ASSET_CACHE_CONTROL="${ASSET_CACHE_CONTROL:-public, max-age=31536000, immutable}"
HTML_CACHE_CONTROL="${HTML_CACHE_CONTROL:-public, max-age=0, s-maxage=86400, must-revalidate}"
REVALIDATE_PATTERNS="${REVALIDATE_PATTERNS:-*.html sw.js service-worker.js manifest.json manifest.webmanifest site.webmanifest robots.txt sitemap.xml favicon.ico .well-known/*}"
PRUNE="${PRUNE:-false}"
INVALIDATION_PATHS="${INVALIDATION_PATHS:-/*}"
WAIT="${WAIT:-true}"
DRY_RUN="${DRY_RUN:-false}"
REQUIRE_INDEX="${REQUIRE_INDEX:-true}"

bool PRUNE "$PRUNE"
bool WAIT "$WAIT"
bool DRY_RUN "$DRY_RUN"
bool REQUIRE_INDEX "$REQUIRE_INDEX"

[[ "$BUCKET" =~ ^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$ ]] || die "BUCKET is not a valid bucket name: '$BUCKET'"
[[ "$DISTRIBUTION_ID" =~ ^[A-Z0-9]{8,32}$ ]] || die "DISTRIBUTION_ID is not a CloudFront distribution ID: '$DISTRIBUTION_ID'"

[[ -d "$SOURCE_DIR" ]] || die "SOURCE_DIR '$SOURCE_DIR' is not a directory. Did the build run?"
if [[ -z "$(find "$SOURCE_DIR" -type f -print -quit)" ]]; then
  die "SOURCE_DIR '$SOURCE_DIR' is empty. Refusing to deploy nothing."
fi
if [[ "$REQUIRE_INDEX" == true && ! -f "$SOURCE_DIR/index.html" ]]; then
  die "SOURCE_DIR '$SOURCE_DIR' has no index.html. Wrong directory? Set REQUIRE_INDEX=false if that is intended."
fi

read -r -a patterns <<<"$REVALIDATE_PATTERNS"
read -r -a paths <<<"$INVALIDATION_PATHS"
[[ ${#paths[@]} -gt 0 ]] || die "INVALIDATION_PATHS is empty"
for p in "${paths[@]}"; do
  [[ "$p" == /* ]] || die "invalidation path must start with /: '$p'"
done

dest="s3://${BUCKET}"
common=(--no-progress)
[[ "$DRY_RUN" == true ]] && common+=(--dryrun)

exclude_revalidate=()
include_revalidate=(--exclude '*')
for p in "${patterns[@]}"; do
  exclude_revalidate+=(--exclude "$p")
  include_revalidate+=(--include "$p")
done

echo "::group::1/4 assets -> ${dest} (${ASSET_CACHE_CONTROL})"
aws s3 sync "$SOURCE_DIR" "$dest" "${common[@]}" \
  --cache-control "$ASSET_CACHE_CONTROL" \
  "${exclude_revalidate[@]}"
echo "::endgroup::"

echo "::group::2/4 html and other revalidated files -> ${dest} (${HTML_CACHE_CONTROL})"
aws s3 sync "$SOURCE_DIR" "$dest" "${common[@]}" \
  --cache-control "$HTML_CACHE_CONTROL" \
  "${include_revalidate[@]}"
echo "::endgroup::"

if [[ "$PRUNE" == true ]]; then
  # Everything is uploaded by now, so --size-only finds nothing to upload
  # (an upload here would lose its Cache-Control) and only deletes.
  echo "::group::3/4 prune objects not in the build"
  aws s3 sync "$SOURCE_DIR" "$dest" "${common[@]}" --delete --size-only
  echo "::endgroup::"
else
  echo "3/4 prune: off (old assets stay; versioning and lifecycle clean up overwrites)"
fi

if [[ "$DRY_RUN" == true ]]; then
  echo "4/4 invalidation: skipped (dry run)"
  exit 0
fi

echo "::group::4/4 invalidate ${paths[*]} on ${DISTRIBUTION_ID}"
invalidation_id="$(aws cloudfront create-invalidation \
  --distribution-id "$DISTRIBUTION_ID" \
  --paths "${paths[@]}" \
  --query 'Invalidation.Id' \
  --output text)"
[[ -n "$invalidation_id" && "$invalidation_id" != None ]] || die "create-invalidation returned no ID"
echo "invalidation ${invalidation_id}"

if [[ "$WAIT" == true ]]; then
  aws cloudfront wait invalidation-completed \
    --distribution-id "$DISTRIBUTION_ID" \
    --id "$invalidation_id"
  echo "invalidation ${invalidation_id} completed"
fi
echo "::endgroup::"

if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
  echo "invalidation-id=${invalidation_id}" >>"$GITHUB_OUTPUT"
fi

#!/usr/bin/env bash
# deploy.sh against a fake aws binary: no AWS credentials, no network.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -r "$tmp"' EXIT

export PATH="$here/fakes:$PATH"
export FAKE_LOG="$tmp/calls.log"
export GITHUB_OUTPUT="$tmp/github_output"

fail() {
  echo "FAIL: $*" >&2
  [[ -f "$FAKE_LOG" ]] && sed 's/^/  log: /' "$FAKE_LOG" >&2
  exit 1
}

# A small build: hashed assets, HTML, and files that are not hashed.
site="$tmp/dist"
mkdir -p "$site/assets" "$site/about"
echo '<!doctype html>' >"$site/index.html"
echo '<!doctype html>' >"$site/about/index.html"
echo 'console.log(1)' >"$site/assets/app.3f9c2b.js"
echo 'User-agent: *' >"$site/robots.txt"

run() {
  : >"$FAKE_LOG"
  : >"$GITHUB_OUTPUT"
  env SOURCE_DIR="$site" BUCKET=web-site-111111111111 DISTRIBUTION_ID=E2EXAMPLE12345 "$@" \
    bash "$root/scripts/deploy.sh" >"$tmp/stdout" 2>"$tmp/stderr"
}

line() { sed -n "${1}p" "$FAKE_LOG"; }

# --- defaults --------------------------------------------------------------

# Run from inside the build so an unquoted *.html would expand to
# index.html. The filters must reach aws untouched.
(cd "$site" && run) || fail "default deploy failed: $(cat "$tmp/stderr")"

[[ "$(wc -l <"$FAKE_LOG")" -eq 4 ]] || fail "default deploy: want 4 aws calls"
echo "ok - default deploy makes four calls: two syncs, invalidate, wait"

l1="$(line 1)"
[[ "$l1" == "aws [s3] [sync] [$site] [s3://web-site-111111111111] [--no-progress] [--cache-control] [public, max-age=31536000, immutable] "* ]] \
  || fail "first sync must upload assets with the immutable Cache-Control: $l1"
[[ "$l1" == *"[--exclude] [*.html]"* && "$l1" == *"[--exclude] [robots.txt]"* ]] \
  || fail "first sync must exclude the revalidated files: $l1"
[[ "$l1" != *"[--include]"* ]] || fail "first sync must not include anything back"
echo "ok - assets go first, immutable, with HTML and robots.txt excluded"

l2="$(line 2)"
[[ "$l2" == *"[--cache-control] [public, max-age=0, s-maxage=86400, must-revalidate] [--exclude] [*] [--include] [*.html]"* ]] \
  || fail "second sync must upload only the revalidated files with the HTML Cache-Control: $l2"
[[ "$l2" == *"[--include] [robots.txt]"* && "$l2" == *"[--include] [.well-known/*]"* ]] \
  || fail "second sync must include every revalidate pattern: $l2"
echo "ok - HTML goes second, after the assets it references"

! grep -q -- '\[--delete\]' "$FAKE_LOG" || fail "prune must be off by default"
echo "ok - nothing is deleted by default"

[[ "$(line 3)" == "aws [cloudfront] [create-invalidation] [--distribution-id] [E2EXAMPLE12345] [--paths] [/*] [--query] [Invalidation.Id] [--output] [text]" ]] \
  || fail "invalidation must be /* on the distribution: $(line 3)"
[[ "$(line 4)" == "aws [cloudfront] [wait] [invalidation-completed] [--distribution-id] [E2EXAMPLE12345] [--id] [I2J0EXAMPLE0001]" ]] \
  || fail "must wait for the invalidation it created: $(line 4)"
echo "ok - invalidates /* and waits for that invalidation"

grep -qx 'invalidation-id=I2J0EXAMPLE0001' "$GITHUB_OUTPUT" || fail "invalidation-id must be written to GITHUB_OUTPUT"
echo "ok - invalidation-id is an output"

# --- prune -----------------------------------------------------------------

run PRUNE=true || fail "prune deploy failed: $(cat "$tmp/stderr")"
[[ "$(line 3)" == *"[--delete] [--size-only]" ]] || fail "third call must be the prune: $(line 3)"
[[ "$(line 3)" != *"--cache-control"* ]] || fail "the prune pass must not set Cache-Control"
[[ "$(line 4)" == *"create-invalidation"* ]] || fail "invalidation must come after the prune"
echo "ok - prune runs after both uploads and before the invalidation"

# --- options ---------------------------------------------------------------

run WAIT=false || fail "no-wait deploy failed"
! grep -q '\[wait\]' "$FAKE_LOG" || fail "WAIT=false must not wait"
echo "ok - WAIT=false does not wait"

run DRY_RUN=true PRUNE=true || fail "dry run failed"
[[ "$(grep -c '\[--dryrun\]' "$FAKE_LOG")" -eq 3 ]] || fail "every sync must be a dry run"
! grep -q 'cloudfront' "$FAKE_LOG" || fail "a dry run must not invalidate"
echo "ok - DRY_RUN syncs with --dryrun and does not invalidate"

run INVALIDATION_PATHS='/index.html /about/*' WAIT=false || fail "custom paths failed"
[[ "$(line 3)" == *"[--paths] [/index.html] [/about/*] [--query]"* ]] || fail "each path must be its own argument: $(line 3)"
echo "ok - custom invalidation paths are passed as separate arguments"

run REVALIDATE_PATTERNS='*.html *.json' WAIT=false || fail "custom patterns failed"
[[ "$(line 2)" == *"[--include] [*.html] [--include] [*.json]" ]] || fail "custom patterns: $(line 2)"
echo "ok - REVALIDATE_PATTERNS replaces the default list"

run HTML_CACHE_CONTROL='no-cache' ASSET_CACHE_CONTROL='public, max-age=600' WAIT=false || fail "custom cache-control failed"
[[ "$(line 1)" == *"[--cache-control] [public, max-age=600]"* && "$(line 2)" == *"[--cache-control] [no-cache]"* ]] \
  || fail "Cache-Control values must pass through unchanged"
echo "ok - Cache-Control values are configurable"

# --- refusals: each must fail before any AWS call --------------------------

refuse() {
  local why="$1"
  shift
  if run "$@"; then fail "$why: should have failed"; fi
  [[ ! -s "$FAKE_LOG" ]] || fail "$why: made an AWS call before refusing"
  echo "ok - refuses $why"
}

refuse "a distribution ID with shell in it" DISTRIBUTION_ID='E2EXAMPLE; rm -rf /'
refuse "a bucket name with a path" BUCKET='web/../other'
refuse "a missing build directory" SOURCE_DIR="$tmp/nope"
refuse "a relative invalidation path" INVALIDATION_PATHS='index.html'
refuse "a non-boolean flag" PRUNE=yes

mkdir "$tmp/empty"
refuse "an empty build directory" SOURCE_DIR="$tmp/empty"
grep -q 'is empty' "$tmp/stderr" || fail "empty dir: wrong message"

mkdir -p "$tmp/noindex"
echo x >"$tmp/noindex/app.js"
refuse "a build without index.html" SOURCE_DIR="$tmp/noindex"
run SOURCE_DIR="$tmp/noindex" REQUIRE_INDEX=false WAIT=false || fail "REQUIRE_INDEX=false must allow it"
echo "ok - REQUIRE_INDEX=false allows a build without index.html"

# --- an invalidation that returns nothing is an error ----------------------

if FAKE_INVALIDATION_ID='' run; then fail "an empty invalidation ID must fail"; fi
echo "ok - an empty invalidation ID fails the deploy"

echo "all deploy.sh tests passed"

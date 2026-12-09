# Caching

Two caches sit between a deploy and a visitor: CloudFront's edge cache
and the browser's. An invalidation clears the first and cannot touch the
second. Everything below follows from that.

## Two kinds of file

The deploy action puts every file in one of two classes, by name.

**Assets** (everything not matched by `revalidate-patterns`):

```
Cache-Control: public, max-age=31536000, immutable
```

Browsers and CloudFront keep them for a year and never ask again. That
is only safe because a build tool puts a content hash in the name: a
changed file is a new URL, and the old URL keeps its old content
forever.

**Revalidated files** (`*.html`, `sw.js`, `manifest.json`,
`robots.txt`, `sitemap.xml`, `favicon.ico`, `.well-known/*` and a few
more):

```
Cache-Control: public, max-age=0, s-maxage=86400, must-revalidate
```

- `max-age=0, must-revalidate`: the browser checks with CloudFront on
  every load. When nothing changed that is a `304 Not Modified` with no
  body.
- `s-maxage=86400`: CloudFront keeps its copy for up to a day without
  asking S3, so HTML is served from the edge, not from the bucket.
- The deploy's invalidation is what makes a new HTML file visible before
  that day is up.

## Why this order

1. Assets are uploaded first. Nothing refers to them yet.
2. HTML is uploaded second. From this moment a cache miss gets the new
   HTML, and every asset it refers to already exists.
3. Old assets are left in place unless `prune` is on, so a tab still
   running the previous build can lazy-load its chunks.
4. The invalidation runs last, so edges drop their copy of the old HTML
   only once the new one is in S3.

## How CloudFront decides

The distribution's cache policy honours the object's `Cache-Control`
(minimum TTL 0, maximum one year). An object with no `Cache-Control` at
all, for example one uploaded by hand, is cached for a day. Cookies,
headers and query strings are not part of the cache key: `/app.js?v=2`
and `/app.js` are the same object.

Responses are compressed with Brotli or gzip at the edge when the
browser asks for it.

## When things go wrong

- **A file you changed under the same name does not update.** It was
  uploaded as an asset. Visitors who already have it keep it for a year;
  an invalidation does not reach their browser. Rename it (hash it), or
  add its pattern to `revalidate-patterns` so the next deploy uploads it
  correctly. Visitors who already cached it still need a hard refresh.

- **You changed `html-cache-control` or `asset-cache-control`.** The new
  value is applied to files the deploy uploads. CI checkouts have fresh
  timestamps, so in practice that is every file on the next deploy.

- **A service worker.** `sw.js` and `service-worker.js` are revalidated
  by default. If yours has another name, add it: a service worker cached
  for a year pins visitors to an old build.

## Changing invalidation-paths

`/*` counts as one path, and the first 1,000 paths a month are free.
Listing individual files (`/index.html /about/index.html`) is rarely
worth it: each one is a path, and the edge would still hold every other
HTML page until `s-maxage` runs out.

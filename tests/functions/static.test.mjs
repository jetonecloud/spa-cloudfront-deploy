import { test } from 'node:test';
import assert from 'node:assert/strict';
import { load, request } from './load.mjs';

const handler = load('static');
const rewrite = (uri) => handler(request(uri)).uri;

test('directory URLs map to their index.html', () => {
  assert.equal(rewrite('/'), '/index.html');
  assert.equal(rewrite('/about/'), '/about/index.html');
  assert.equal(rewrite('/blog/2026/hello/'), '/blog/2026/hello/index.html');
});

test('pretty URLs without a trailing slash map to their index.html', () => {
  assert.equal(rewrite('/about'), '/about/index.html');
  assert.equal(rewrite('/blog/2026/hello'), '/blog/2026/hello/index.html');
});

test('files are passed through unchanged', () => {
  for (const uri of ['/style.css', '/about/index.html', '/404.html', '/feed.xml']) {
    assert.equal(rewrite(uri), uri, uri);
  }
});

test('nothing is rewritten to the root index.html', () => {
  assert.notEqual(rewrite('/missing-page'), '/index.html');
});

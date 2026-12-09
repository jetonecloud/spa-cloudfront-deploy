import { test } from 'node:test';
import assert from 'node:assert/strict';
import { load, request } from './load.mjs';

const handler = load('spa');
const rewrite = (uri) => handler(request(uri)).uri;

test('client-side routes are served index.html', () => {
  for (const uri of ['/', '/dashboard', '/users/42', '/settings/', '/a/b/c']) {
    assert.equal(rewrite(uri), '/index.html', uri);
  }
});

test('files with an extension are passed through, so a missing asset is a 404', () => {
  for (const uri of ['/index.html', '/assets/app.3f9c2b.js', '/favicon.ico', '/robots.txt', '/img/logo.svg']) {
    assert.equal(rewrite(uri), uri, uri);
  }
});

test('/.well-known/ is never rewritten', () => {
  assert.equal(rewrite('/.well-known/security.txt'), '/.well-known/security.txt');
  assert.equal(rewrite('/.well-known/apple-app-site-association'), '/.well-known/apple-app-site-association');
});

test('a dot in an earlier segment does not count as an extension', () => {
  assert.equal(rewrite('/v1.2/docs'), '/index.html');
});

test('headers, query string and method are left alone', () => {
  const event = request('/route');
  event.request.querystring = { q: { value: 'x' } };
  const out = handler(event);
  assert.deepEqual(out.querystring, { q: { value: 'x' } });
  assert.equal(out.method, 'GET');
});

// Loads a CloudFront Function file the way the runtime sees it: a plain
// script that defines handler(), with no module system.
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');

export function load(mode) {
  const file = join(root, 'terraform', 'modules', 'static-site', 'functions', `${mode}.js`);
  const src = readFileSync(file, 'utf8');
  // eslint-disable-next-line no-new-func
  return new Function(`${src}\nreturn handler;`)();
}

export function request(uri) {
  return {
    version: '1.0',
    context: { eventType: 'viewer-request' },
    viewer: { ip: '203.0.113.10' },
    request: { method: 'GET', uri, querystring: {}, headers: {}, cookies: {} },
  };
}

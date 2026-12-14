const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const { createHandler } = require('../src/app');

let server;
let base;

before(async () => {
  server = http.createServer(createHandler('abc123'));
  await new Promise((resolve) => server.listen(0, resolve));
  base = `http://127.0.0.1:${server.address().port}`;
});

after(() => server.close());

test('GET /healthz reports ok and the version', async () => {
  const res = await fetch(`${base}/healthz`);
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { status: 'ok', version: 'abc123' });
});

test('GET / greets with the version', async () => {
  const res = await fetch(`${base}/`);
  assert.equal(res.status, 200);
  assert.equal(res.headers.get('x-app-version'), 'abc123');
  assert.match(await res.text(), /abc123/);
});

test('unknown paths return 404', async () => {
  const res = await fetch(`${base}/nope`);
  assert.equal(res.status, 404);
});

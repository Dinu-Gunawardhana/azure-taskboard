// Automated tests. GitHub Actions runs these on every push;
// if any test fails, the pipeline stops and nothing is deployed.
const { test, before, after } = require('node:test');
const assert = require('node:assert');
const { createApp } = require('../src/app');

let server;
let base;
before(async () => {
  server = createApp().listen(0);
  await new Promise((r) => server.once('listening', r));
  base = `http://127.0.0.1:${server.address().port}`;
});
after(() => server.close());

test('health check returns ok', async () => {
  const res = await fetch(`${base}/health`);
  assert.strictEqual(res.status, 200);
  assert.deepStrictEqual(await res.json(), { status: 'ok' });
});

test('can create, toggle and delete a task', async () => {
  const created = await fetch(`${base}/api/tasks`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ title: 'Write tests' }),
  });
  assert.strictEqual(created.status, 201);
  const task = await created.json();
  assert.strictEqual(task.done, false);

  const toggled = await (await fetch(`${base}/api/tasks/${task.id}`, { method: 'PATCH' })).json();
  assert.strictEqual(toggled.done, true);

  const del = await fetch(`${base}/api/tasks/${task.id}`, { method: 'DELETE' });
  assert.strictEqual(del.status, 204);
});

test('rejects a task without a title', async () => {
  const res = await fetch(`${base}/api/tasks`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ title: '   ' }),
  });
  assert.strictEqual(res.status, 400);
});

test('exposes Prometheus metrics', async () => {
  const text = await (await fetch(`${base}/metrics`)).text();
  assert.match(text, /http_requests_total/);
  assert.match(text, /tasks_total/);
});

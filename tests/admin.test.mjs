// Runs the admin page's server on a pretend drive.
import assert from 'node:assert/strict';
import { request } from 'node:http';
import { mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import test from 'node:test';
import { createAdmin, displayTitle } from '../scripts/admin.mjs';
import { driveFrom } from '../scripts/make-pictures.mjs';

const root = resolve('dist/admin-test');

test('titles and drive letters', () => {
  assert.equal(displayTitle('The.Example.2020.2160p.BluRay.mkv'), 'The Example (2020)');
  assert.equal(displayTitle('Example Film (2020) [1080p].mkv'), 'Example Film (2020)');
  assert.equal(displayTitle('1917.2019.1080p.mkv'), '1917 (2019)');
  assert.equal(displayTitle('2012.mkv'), '2012');
  assert.equal(displayTitle('holiday_clip.mp4'), 'holiday clip');
  for (const bad of [undefined, '', 'C', 'c:', 'E:/Movies', '..']) assert.equal(driveFrom(bad), null);
});

test('adding, replacing and removing pictures', async (t) => {
  rmSync(root, { recursive: true, force: true });
  mkdirSync(`${root}/Movies`, { recursive: true });
  writeFileSync(`${root}/Movies/Example.2020.mkv`, 'video');
  const { server, token } = createAdmin(root);
  await new Promise((done) => server.listen(0, '127.0.0.1', done));
  t.after(() => { server.closeAllConnections(); server.close(); });
  const base = `http://127.0.0.1:${server.address().port}`;
  const call = (method, path, body, headers = { 'X-Token': token }) => fetch(base + path, { method, body, headers });
  const files = () => readdirSync(`${root}/_TVApp/pictures`);
  const picture = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff]), Buffer.alloc(500, 1)]);

  assert.ok((await (await fetch(base)).text()).includes(token));
  const [video] = await (await call('GET', '/videos')).json();
  assert.equal(video.title, 'Example (2020)');
  const path = `/videos/${video.id}/poster`;

  const first = await (await call('PUT', path, picture)).json();
  assert.match(first.poster, /^[0-9a-f]{12}_poster_[0-9a-z]+\.jpg$/);
  assert.deepEqual(Buffer.from(await (await call('GET', `/pictures/${first.poster}`)).arrayBuffer()), picture);
  const second = await (await call('PUT', path, picture)).json();
  assert.notEqual(second.poster, first.poster);
  assert.deepEqual(files(), [second.poster]);

  // Nothing else gets in
  assert.equal((await call('PUT', path, picture, {})).status, 403);
  assert.equal((await call('PUT', path, picture, { 'X-Token': 'x'.repeat(32) })).status, 403);
  assert.equal((await call('PUT', path, '<script>'.repeat(50))).status, 400);
  assert.equal((await call('PUT', path, Buffer.alloc(9 * 1024 * 1024, 0xff))).status, 413);
  assert.equal((await call('PUT', '/videos/000000000000/poster', picture)).status, 404);
  assert.equal((await call('GET', '/pictures/..%2f..%2fMovies%2fExample.2020.mkv')).status, 404);
  const otherHost = await new Promise((done) => request(base, { headers: { Host: 'evil.example' } }, (r) => { r.resume(); done(r.statusCode); }).end());
  assert.equal(otherHost, 403);
  assert.deepEqual(files(), [second.poster]);

  assert.equal((await (await call('DELETE', path)).json()).poster, null);
  assert.deepEqual(files(), []);
  assert.equal(readFileSync(`${root}/Movies/Example.2020.mkv`, 'utf8'), 'video');
});

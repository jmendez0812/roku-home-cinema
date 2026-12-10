// Runs the admin page's server on a pretend drive.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { request } from 'node:http';
import { mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import test from 'node:test';
import { createAdmin } from '../scripts/admin.mjs';
import { driveFrom } from '../scripts/drive.mjs';
import { automaticDetails } from '../scripts/names.mjs';

const root = resolve('dist/admin-test');

test('the page and the TV agree on titles and sections', () => {
  const paths = [
    'Example.Film.2020.2160p.BluRay.x265-GRP.mkv', 'Movies/Example Film (2020) [1080p].mkv', 'Movies/1917.2019.1080p.mkv', 'Movies/2012.mkv',
    'Movies/Runner 2049 (2017)/movie_final.mkv', 'Movies/Runner.2049.2160p.mkv', 'Movies/Sets/Mr. Example.mp4', 'Movies/1080p.mkv', 'Movies/Future 2090.mkv',
    'Files/holiday_clip.mp4', 'Files/Christmas 2019.mp4', 'Files/Film.2011.720p.mp4', 'Files/2024-01-02 10-00-00.mkv', 'Files/Show.Name.S01E10.1080p.mkv',
    'Show Name - s1e2.mp4', 'TV Shows/Special (2010).mkv', 'Family Videos/2024/Beach_Trip/clip1.mp4', 'PICTURES/a.mov', 'constructor/b.mp4',
  ];
  const choices = [null, 'movies', 'tv', 'family', 'other'];
  const info = { title: ' Given ', year: 1990, description: 'About', genres: [] };
  const cases = paths.flatMap((path) => choices.flatMap((chosen) => [true, false].flatMap((onlyVideo) => [null, info].map((given) => ({ path, chosen, onlyVideo, info: given })))));
  const quote = (value) => `"${JSON.stringify(value).replaceAll('"', '""')}"`;
  mkdirSync('dist', { recursive: true });
  writeFileSync('dist/names-test.brs', `sub Main()
    for each one in ParseJson(${quote(cases)})
      parts = one.path.Split("/")
      name = parts.Pop()
      folder = "ext1:/"
      for each part in parts
        folder = folder + part + "/"
      end for
      videos = [{ id: "a", name: name, size: 1, added: 0 }]
      if not one.onlyVideo then videos.Push({ id: "b", name: "x.mp4", size: 1, added: 0 })
      edit = {}
      if one.chosen <> invalid then edit.section = one.chosen
      item = BuildFolder({ path: folder, videos: videos, images: [], subtitles: [] }, "ext1:/", one.info, 2027, { a: edit }).videos[0]
      print "RESULT " + FormatJson([item.title, item.year, item.description, item.category])
    end for
  end sub`);
  const output = execFileSync(process.execPath, ['node_modules/@rokucommunity/brs/bin/cli.js', 'source/media.brs', 'source/library.brs', 'source/tracks.brs', 'dist/names-test.brs'], { encoding: 'utf8' });
  const onTv = output.split(/\r?\n/).filter((line) => line.startsWith('RESULT ')).map((line) => JSON.parse(line.slice(7)));
  assert.equal(onTv.length, cases.length);
  cases.forEach(({ path, ...options }, i) => {
    const { title, year, description, section } = automaticDetails(path, { ...options, maxYear: 2027 });
    assert.deepEqual([title, year, description, options.chosen ?? section], onTv[i], JSON.stringify(cases[i]));
  });
});

test('drive letters', () => {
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
  const [video] = (await (await call('GET', '/videos')).json()).videos;
  assert.equal(video.automatic.title, 'Example');
  assert.equal(video.automatic.year, 2020);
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

test('changing details', async (t) => {
  const drive = resolve('dist/admin-edit-test');
  rmSync(drive, { recursive: true, force: true });
  mkdirSync(`${drive}/Files`, { recursive: true });
  writeFileSync(`${drive}/Files/clip.mp4`, 'video');
  writeFileSync(`${drive}/Files/Other.Film.2011.mp4`, 'video');
  const { server, token } = createAdmin(drive);
  await new Promise((done) => server.listen(0, '127.0.0.1', done));
  t.after(() => { server.closeAllConnections(); server.close(); });
  const base = `http://127.0.0.1:${server.address().port}`;
  const all = async () => (await fetch(`${base}/videos`, { headers: { 'X-Token': token } })).json();
  const change = (id, body, headers = { 'X-Token': token }) => fetch(`${base}/videos/${id}/details`, { method: 'PATCH', headers, body: typeof body === 'string' ? body : JSON.stringify(body) });
  const main = `${drive}/_TVApp/library.json`;
  const backup = `${drive}/_TVApp/library.backup.json`;
  const saved = (file = main) => JSON.parse(readFileSync(file, 'utf8')).videos;

  const clip = (await all()).videos.find((v) => v.path.endsWith('clip.mp4'));
  const film = (await all()).videos.find((v) => v.path.includes('2011'));
  assert.equal(clip.automatic.section, 'other');

  // Only what changed is stored, and each change keeps the others.
  assert.equal((await (await change(clip.id, { title: ' Ni\u00f1o\n film ' })).json()).edit.title, 'Ni\u00f1o film');
  await change(clip.id, { year: 1999 });
  await change(film.id, { section: 'movies' });
  assert.deepEqual(saved(), { [clip.id]: { title: 'Ni\u00f1o film', file: 'Files/clip.mp4', year: 1999 }, [film.id]: { section: 'movies', file: 'Files/Other.Film.2011.mp4' } });
  assert.equal((await all()).videos.find((v) => v.id === film.id).automatic.title, 'Other Film');
  await change(clip.id, { genres: [' Action ', 'action', 'Comedy  Drama', ''] });
  assert.deepEqual(saved()[clip.id].genres, ['Action', 'Comedy Drama']);
  assert.deepEqual((await all()).videos.find((v) => v.id === clip.id).edit.genres, ['Action', 'Comedy Drama']);
  await change(clip.id, { genres: null });
  assert.equal(saved()[clip.id].genres, undefined);
  await change(clip.id, { hidden: true });
  assert.equal((await all()).videos.find((v) => v.id === clip.id).edit.hidden, true);
  await change(clip.id, { hidden: false, title: '' });
  assert.deepEqual(saved()[clip.id], { file: 'Files/clip.mp4', year: 1999 });
  assert.equal(saved(backup)[clip.id].hidden, true);

  // Nothing else gets in
  const before = readFileSync(main, 'utf8');
  for (const bad of ['{', '[]', '{}', 'null', { title: 5 }, { title: 'x'.repeat(151) }, { year: '2020' }, { year: 20 }, { year: 2020.5 }, { section: 'photos' }, { hidden: 1 }, { genres: 'Action' }, { genres: [5] }, { genres: ['x'.repeat(31)] }, { genres: Array.from({ length: 11 }, (_, i) => `g${i}`) }, { file: 'x' }, '{"__proto__":{"a":1}}']) {
    assert.equal((await change(clip.id, bad)).status, 400, JSON.stringify(bad));
  }
  assert.equal((await change(clip.id, { title: 'x' }, {})).status, 403);
  assert.equal((await change('000000000000', { title: 'x' })).status, 404);
  assert.equal(readFileSync(main, 'utf8'), before);

  // Back to automatic leaves no trace.
  await change(clip.id, { year: null });
  assert.deepEqual(Object.keys(saved()), [film.id]);

  // A damaged file is kept, and the copy from the save before is used.
  writeFileSync(main, '{"videos":{');
  const recovered = await all();
  assert.equal(recovered.isDamaged, true);
  assert.equal(recovered.videos.find((v) => v.id === clip.id).edit.year, 1999);
  await change(clip.id, { title: 'Again' });
  assert.equal((await all()).isDamaged, false);
  assert.deepEqual(Object.keys(saved()).sort(), [clip.id, film.id].sort());
  const names = readdirSync(`${drive}/_TVApp`);
  const damaged = names.filter((n) => n.startsWith('library.damaged-'));
  assert.equal(damaged.length, 1);
  assert.equal(readFileSync(`${drive}/_TVApp/${damaged[0]}`, 'utf8'), '{"videos":{');
  assert.equal(saved(backup)[clip.id].year, 1999);
  assert.ok(!names.includes('library.tmp'));
  assert.equal(readFileSync(`${drive}/Files/clip.mp4`, 'utf8'), 'video');
});

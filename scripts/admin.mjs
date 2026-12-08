// The admin page on this PC: add your own pictures to the videos on the SSD.
// Only this PC can open it. Videos are never changed. The one folder written to is _TVApp\pictures.
// Usage: .\admin E     (the SSD's letter)
import { execFile } from 'node:child_process';
import { randomBytes, timingSafeEqual } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, readdirSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { join, relative, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { driveFrom } from './drive.mjs';
import { findVideos } from './make-pictures.mjs';

const MAX_BYTES = 8 * 1024 * 1024;

// "The.Example.2020.2160p.BluRay.mkv" becomes "The Example (2020)". Only for this page: the TV has its own rules.
export function displayTitle(fileName) {
  let text = fileName.replace(/\.[^.]+$/, '').replaceAll('_', ' ');
  if (!text.includes(' ')) text = text.replaceAll('.', ' ');
  text = text.replace(/^(.+?)[ ([-]+(?:2160p|1080[pi]|720p|480p|4k|uhd|blu-?ray|b[dr]rip|web-?rip|web-dl|hdtv|remux|[xh][ .]?26[45]|hevc|hdr10|hdr)(?![a-z0-9]).*$/i, '$1');
  const year = /^(.*[^ ([]) *[ ([]((?:19|20)\d\d)(?:[)\] ].*)?$/.exec(text);
  return (year ? `${year[1]} (${year[2]})` : text).trim();
}

export function createAdmin(root) {
  const folder = join(root, '_TVApp', 'pictures');
  const token = randomBytes(16).toString('hex');
  const videos = findVideos(root).map(({ file, id }) => {
    const path = relative(root, file).replaceAll('\\', '/');
    return { id, title: displayTitle(path.split('/').pop()), path };
  }).sort((a, b) => a.title.localeCompare(b.title));
  const ids = new Set(videos.map((v) => v.id));
  const names = () => (existsSync(folder) ? readdirSync(folder) : []);
  const custom = (list, id, kind) => list.filter((n) => n.startsWith(`${id}_${kind}_`) && n.endsWith('.jpg'));

  function list() {
    const files = names();
    return videos.map((v) => ({
      ...v,
      still: files.includes(`${v.id}.jpg`) ? `${v.id}.jpg` : null,
      poster: custom(files, v.id, 'poster').at(-1) ?? null,
      wide: custom(files, v.id, 'wide').at(-1) ?? null,
    }));
  }

  function save(id, kind, bytes) {
    mkdirSync(folder, { recursive: true });
    const old = custom(names(), id, kind);
    // A new name every time, because the TV remembers pictures by name.
    const name = `${id}_${kind}_${Date.now().toString(36)}${randomBytes(2).toString('hex')}.jpg`;
    const temporary = join(folder, `${id}.upload.tmp.jpg`);
    writeFileSync(temporary, bytes);
    renameSync(temporary, join(folder, name));
    old.forEach((n) => rmSync(join(folder, n)));
  }

  async function readBody(request) {
    const parts = [];
    let size = 0;
    for await (const part of request) {
      size += part.length;
      if (size <= MAX_BYTES) parts.push(part);
    }
    return size <= MAX_BYTES ? Buffer.concat(parts) : null;
  }

  const server = createServer(async (request, response) => {
    const send = (status, type, body) => {
      response.writeHead(status, {
        'Content-Type': type, 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff', 'X-Frame-Options': 'DENY',
        'Content-Security-Policy': "default-src 'none'; img-src 'self' blob:; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; frame-ancestors 'none'",
      });
      response.end(body);
    };
    const fail = (status, text) => send(status, 'text/plain; charset=utf-8', text);
    try {
      // Other websites open in the same browser must not be able to reach this page.
      if (request.headers.host !== `127.0.0.1:${server.address().port}`) return fail(403, 'Not allowed');
      const { pathname } = new URL(request.url, 'http://127.0.0.1');

      if (request.method === 'GET' && pathname === '/') {
        return send(200, 'text/html; charset=utf-8', readFileSync(new URL('./admin.html', import.meta.url), 'utf8').replace('__TOKEN__', token));
      }
      const picture = /^\/pictures\/([0-9a-f]{12}(?:_(?:poster|wide)_[0-9a-z]+)?\.jpg)$/.exec(pathname);
      if (request.method === 'GET' && picture) {
        const file = join(folder, picture[1]);
        return existsSync(file) ? send(200, 'image/jpeg', readFileSync(file)) : fail(404, 'Not found');
      }

      const given = Buffer.from(String(request.headers['x-token'] ?? ''));
      if (given.length !== token.length || !timingSafeEqual(given, Buffer.from(token))) return fail(403, 'Not allowed. Reload the page.');
      if (request.method === 'GET' && pathname === '/videos') return send(200, 'application/json', JSON.stringify(list()));

      const target = /^\/videos\/([0-9a-f]{12})\/(poster|wide)$/.exec(pathname);
      if (!target || !ids.has(target[1])) return fail(404, 'Not found');
      const [, id, kind] = target;
      if (!existsSync(root)) return fail(503, 'The SSD is no longer connected.');
      if (request.method === 'PUT') {
        const bytes = await readBody(request);
        if (!bytes) return fail(413, 'That picture is too large.');
        if (bytes.length < 100 || bytes.readUIntBE(0, 3) !== 0xffd8ff) return fail(400, 'That is not a picture.');
        save(id, kind, bytes);
      } else if (request.method === 'DELETE') {
        custom(names(), id, kind).forEach((n) => rmSync(join(folder, n)));
      } else {
        return fail(405, 'Not allowed');
      }
      return send(200, 'application/json', JSON.stringify(list().find((v) => v.id === id)));
    } catch {
      return fail(500, "Couldn't save. Check that the SSD is connected and not full.");
    }
  });
  return { server, token };
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  const root = driveFrom(process.argv[2]);
  if (!root) {
    console.error("Give the SSD's letter as shown in File Explorer, for example:  .\\admin E");
    process.exitCode = 1;
  } else {
    const { server } = createAdmin(root);
    // Port 0 picks any free one.
    server.listen(0, '127.0.0.1', () => {
      const address = `http://127.0.0.1:${server.address().port}/`;
      console.log(`The admin page is open at ${address}`);
      console.log('Press Ctrl+C here when you are done, then eject the SSD and plug it back into the TV.');
      execFile('explorer.exe', [address], () => {});
    });
  }
}

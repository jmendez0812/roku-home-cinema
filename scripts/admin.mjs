// The admin page on this PC: your own pictures, titles and sections for the videos on the SSD.
// Only this PC can open it. Videos are never changed, moved or renamed. It writes only to _TVApp on the SSD.
// Usage: .\admin E     (the SSD's letter)
import { execFile } from 'node:child_process';
import { randomBytes, timingSafeEqual } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, readdirSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { dirname, join, relative, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { driveFrom } from './drive.mjs';
import { checkChange, openEdits, usableEdit } from './edits.mjs';
import { findVideos } from './make-pictures.mjs';
import { relink } from './relink.mjs';
import { automaticDetails } from './names.mjs';

const MAX_BYTES = 8 * 1024 * 1024;

function readInfo(folder) {
  try {
    return JSON.parse(readFileSync(join(folder, 'info.json'), 'utf8').replace(/^\uFEFF/, ''));
  } catch {
    return null;
  }
}

export function createAdmin(root) {
  const folder = join(root, '_TVApp', 'pictures');
  const token = randomBytes(16).toString('hex');
  const edits = openEdits(root);
  const moved = relink(root);
  if (moved > 0) console.log(`${moved} moved or renamed videos have their pictures and changes again.`);
  const found = findVideos(root);
  const inFolder = Map.groupBy(found, ({ file }) => dirname(file));
  const videos = new Map(found.map(({ file, id }) => {
    const onlyVideo = inFolder.get(dirname(file)).length === 1;
    return [id, { path: relative(root, file).replaceAll('\\', '/'), onlyVideo, info: onlyVideo ? readInfo(dirname(file)) : null }];
  }));
  const names = () => (existsSync(folder) ? readdirSync(folder) : []);
  const custom = (list, id, kind) => list.filter((n) => n.startsWith(`${id}_${kind}_`) && n.endsWith('.jpg'));

  function list() {
    const files = names();
    const { data, isDamaged } = edits.read();
    const all = [...videos].map(([id, { path, onlyVideo, info }]) => {
      const edit = usableEdit(data.videos[id]);
      return {
        id,
        path,
        edit,
        automatic: automaticDetails(path, { onlyVideo, info, chosen: edit.section }),
        still: files.includes(`${id}.jpg`) ? `${id}.jpg` : null,
        poster: custom(files, id, 'poster').at(-1) ?? null,
        wide: custom(files, id, 'wide').at(-1) ?? null,
      };
    });
    const title = (v) => v.edit.title ?? v.automatic.title;
    return { isDamaged, videos: all.sort((a, b) => title(a).localeCompare(title(b)) || a.path.localeCompare(b.path, undefined, { numeric: true })) };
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

      const target = /^\/videos\/([0-9a-f]{12})\/(poster|wide|details)$/.exec(pathname);
      if (!target || !videos.has(target[1])) return fail(404, 'Not found');
      const [, id, kind] = target;
      if (!existsSync(root)) return fail(503, 'The SSD is no longer connected.');
      if (kind === 'details') {
        if (request.method !== 'PATCH') return fail(405, 'Not allowed');
        const bytes = await readBody(request);
        if (!bytes) return fail(413, 'That text is too long.');
        const { change, problem } = checkChange(bytes.toString('utf8'));
        if (problem) return fail(400, problem);
        edits.save(id, videos.get(id).path, change);
      } else if (request.method === 'PUT') {
        const bytes = await readBody(request);
        if (!bytes) return fail(413, 'That picture is too large.');
        if (bytes.length < 100 || bytes.readUIntBE(0, 3) !== 0xffd8ff) return fail(400, 'That is not a picture.');
        save(id, kind, bytes);
      } else if (request.method === 'DELETE') {
        custom(names(), id, kind).forEach((n) => rmSync(join(folder, n)));
      } else {
        return fail(405, 'Not allowed');
      }
      return send(200, 'application/json', JSON.stringify(list().videos.find((v) => v.id === id)));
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

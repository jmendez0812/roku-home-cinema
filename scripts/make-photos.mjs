// Makes two copies of every photo for the TV: a small square for the grid, and one the size of the screen.
// They load much faster than the originals, and sideways phone photos are turned upright.
// Photos are only read. The one folder written to is _TVApp\photos, which also loses the copies of deleted photos.
import { existsSync, mkdirSync, readdirSync, renameSync, rmSync, statSync, utimesSync } from 'node:fs';
import { join } from 'node:path';
import { albumId, ffmpeg, SKIPPED } from './drive.mjs';

const PHOTO = /^[^.].*\.(jpe?g|png)$/i;
// Pictures there are artwork. Must match CategoryFor in source/library.brs.
const ARTWORK_FOLDERS = /^(movies?|films|tv series|tv shows|tv|series|shows)$/i;
// Must match the tiles in components/AlbumView.brs.
const SMALL = 264;

// Returns [{ folder, names }], following the same rules as source/scanner.brs.
export function findAlbums(root, folder = '', depth = 0, isProgram = false) {
  let entries;
  try {
    entries = readdirSync(join(root, folder), { withFileTypes: true });
  } catch {
    return [];
  }
  const inProgram = isProgram || entries.some((entry) => /\.dll$/i.test(entry.name));
  const names = inProgram ? [] : entries.filter((entry) => entry.isFile() && PHOTO.test(entry.name)).map((entry) => entry.name);
  const albums = names.length ? [{ folder, names }] : [];
  for (const entry of entries) {
    if (!entry.isDirectory() || SKIPPED.test(entry.name) || depth >= 12) continue;
    if (depth === 0 && ARTWORK_FOLDERS.test(entry.name)) continue;
    albums.push(...findAlbums(root, `${folder}${entry.name}/`, depth + 1, inProgram));
  }
  return albums;
}

// A copy gets its photo's date, so a photo that was replaced gets new copies. Some drives round to 2 seconds.
function isCurrent(copy, modified) {
  return existsSync(copy) && Math.abs(statSync(copy).mtimeMs - modified) < 2500;
}

async function copyPhoto({ file, large, small, modified }, temporary) {
  const parts = [`${temporary}_large.jpg`, `${temporary}_small.jpg`];
  // Location and other details stay out of the copies.
  const output = ['-map_metadata', '-1', '-frames:v', '1', '-update', '1', '-q:v', '3'];
  await ffmpeg('-loglevel', 'error', '-threads', '1', '-f', 'image2', '-pattern_type', 'none', '-i', file, '-filter_complex',
    "[0:v]split[a][b];[a]scale='min(1920,iw)':'min(1080,ih)':force_original_aspect_ratio=decrease:force_divisible_by=2,setsar=1,format=yuvj420p[large];"
    + `[b]scale=${SMALL}:${SMALL}:force_original_aspect_ratio=increase,crop=${SMALL}:${SMALL},setsar=1,format=yuvj420p[small]`,
    '-map', '[large]', ...output, parts[0], '-map', '[small]', ...output, parts[1]);
  // The small one goes last: the TV uses both once it finds that.
  for (const [i, target] of [large, small].entries()) {
    utimesSync(parts[i], new Date(modified), new Date(modified));
    renameSync(parts[i], target);
  }
}

function removeOld(out, wanted) {
  for (const id of readdirSync(out)) {
    if (!/^[0-9a-f]{12}$/.test(id)) continue;
    if (!wanted.has(id)) {
      rmSync(join(out, id), { recursive: true });
      continue;
    }
    for (const size of ['large', 'small']) {
      for (const name of readdirSync(join(out, id, size))) if (!wanted.get(id).has(name)) rmSync(join(out, id, size, name));
    }
  }
}

export async function copyPhotos(root, log = console.log) {
  const out = join(root, '_TVApp', 'photos');
  const albums = findAlbums(root);
  const total = albums.reduce((sum, album) => sum + album.names.length, 0);
  log(`${total} photos found.`);
  if (total === 0 && !existsSync(out)) return { made: 0, failed: 0 };
  const working = join(out, 'working');
  rmSync(working, { recursive: true, force: true });
  mkdirSync(working, { recursive: true });

  const wanted = new Map();
  const todo = [];
  for (const { folder, names } of albums) {
    const id = albumId(folder);
    wanted.set(id, new Set(names.map((name) => `${name}.jpg`)));
    for (const size of ['large', 'small']) mkdirSync(join(out, id, size), { recursive: true });
    for (const name of names) {
      const file = join(root, folder, name);
      const photo = { file, modified: statSync(file).mtimeMs, large: join(out, id, 'large', `${name}.jpg`), small: join(out, id, 'small', `${name}.jpg`) };
      if (!isCurrent(photo.large, photo.modified) || !isCurrent(photo.small, photo.modified)) todo.push(photo);
    }
  }
  removeOld(out, wanted);

  let next = 0;
  let failed = 0;
  let finished = 0;
  const worker = async () => {
    while (next < todo.length) {
      const i = next++;
      // Numbers only, so this text can be shared without naming any photo.
      try {
        await copyPhoto(todo[i], join(working, String(i)));
      } catch (error) {
        if (error.code === 'ENOSPC') throw error;
        failed++;
        // Without its copies, the TV tries the photo itself.
        for (const copy of [todo[i].small, todo[i].large]) rmSync(copy, { force: true });
      }
      finished++;
      if (finished % 100 === 0) log(`${finished} of ${todo.length} photos`);
    }
  };
  await Promise.all(Array.from({ length: 6 }, worker));
  rmSync(working, { recursive: true, force: true });
  const made = todo.length - failed;
  log(`Photos finished. ${made} copied, ${total - todo.length} already there, ${failed} skipped.`);
  return { made, failed };
}

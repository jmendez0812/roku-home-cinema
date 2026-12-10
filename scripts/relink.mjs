// A video's id comes from its place on the SSD and its size (scripts/drive.mjs), so moving it to another folder,
// or renaming it, gives it a new id and it loses its pictures, clip and admin changes. This finds what was made
// under the old id and moves it to the new one. Only files in _TVApp change. Videos are never touched.
import { existsSync, readdirSync, renameSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';
import { SKIPPED, videoId } from './drive.mjs';
import { openEdits } from './edits.mjs';
import { findVideos } from './make-pictures.mjs';

const ID = /^([0-9a-f]{12})(?![0-9a-f])/;

// Every folder on the drive, like "" and "Movies/Old/"
function allFolders(root, folder = '', depth = 0, found = ['']) {
  let entries;
  try {
    entries = readdirSync(join(root, folder), { withFileTypes: true });
  } catch {
    return found;
  }
  for (const entry of entries) {
    if (!entry.isDirectory() || SKIPPED.test(entry.name)) continue;
    found.push(`${folder}${entry.name}/`);
    if (depth < 12) allFolders(root, `${folder}${entry.name}/`, depth + 1, found);
  }
  return found;
}

// Returns how many videos found their things again.
export function relink(root) {
  const out = join(root, '_TVApp', 'pictures');
  const edits = openEdits(root);
  const videos = findVideos(root).map(({ file, id }) => {
    const path = relative(root, file).replaceAll('\\', '/');
    return { id, path, name: path.slice(path.lastIndexOf('/') + 1), size: statSync(file).size };
  });
  const current = new Set(videos.map(({ id }) => id));
  const names = existsSync(out) ? readdirSync(out).filter((n) => !n.includes('.tmp.')) : [];
  const { data } = edits.read();

  const owned = new Set([...names.map((n) => ID.exec(n)?.[1]), ...Object.keys(data.videos)].filter(Boolean));
  const lost = [...owned].filter((id) => !current.has(id));
  if (lost.length === 0) return 0;
  // Only videos with nothing of their own can take over what another id left.
  const bare = videos.filter(({ id }) => !owned.has(id));
  const wasIn = Object.values(data.videos).map((v) => v?.file).filter((f) => typeof f === 'string').map((f) => f.slice(0, f.lastIndexOf('/') + 1));
  const folders = [...new Set([...allFolders(root), ...wasIn])];

  let moved = 0;
  for (const old of lost) {
    // The admin page wrote down where the video was, which also finds a renamed video of the same size.
    const was = data.videos[old]?.file;
    let matches = typeof was === 'string' ? bare.filter(({ size }) => videoId(was, size) === old) : [];
    // Otherwise, the same name and size in some other folder
    if (matches.length === 0) matches = bare.filter(({ name, size }) => folders.some((folder) => videoId(folder + name, size) === old));
    if (matches.length !== 1) continue;
    const [video] = matches;
    for (const name of names.filter((n) => n.startsWith(old))) {
      const target = join(out, video.id + name.slice(old.length));
      if (!existsSync(target)) renameSync(join(out, name), target);
    }
    if (data.videos[old]) edits.move(old, video.id, video.path);
    bare.splice(bare.indexOf(video), 1);
    moved++;
  }
  return moved;
}

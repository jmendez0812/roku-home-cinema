// Makes a still and a short silent clip of every video on the SSD, for the cards and previews on the TV.
// Everything stays on this PC and the SSD. Videos are only read. The one folder written to is _TVApp\pictures.
// Usage: .\pictures E     (the SSD's letter)     Safe to stop and run again: finished videos are skipped.
import { execFile } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readdirSync, renameSync, rmSync, statSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { promisify } from 'node:util';

const run = promisify(execFile);
const VIDEO = /\.(mkv|mp4|m4v|mov|webm)$/i;
// The same folders the TV app skips, in source/media.brs
const SKIPPED = /^([.$].*|_tvapp|system volume information|recycler|found\.000)$/i;
const CLIP_SECONDS = 20;

// Must match videoIdFor in components/ScanTask.brs.
export const videoId = (path, size) => createHash('md5').update(`${path}|${size}`).digest('hex').slice(0, 12);

// "E", "E:" or "E:\\" becomes "E:\\". Anything else, or the Windows drive, becomes null.
export function driveFrom(text = '') {
  const letter = /^([a-z]):?[\\/]?$/i.exec(text)?.[1]?.toUpperCase();
  return letter && letter !== 'C' && existsSync(`${letter}:\\`) ? `${letter}:\\` : null;
}

export function findVideos(root, folder = '', depth = 0) {
  let entries;
  try {
    entries = readdirSync(join(root, folder), { withFileTypes: true });
  } catch {
    return [];
  }
  const found = [];
  for (const entry of entries) {
    if (SKIPPED.test(entry.name)) continue;
    const path = folder + entry.name;
    if (entry.isDirectory()) {
      if (depth < 12) found.push(...findVideos(root, `${path}/`, depth + 1));
    } else if (entry.isFile() && VIDEO.test(entry.name)) {
      found.push({ file: join(root, path), id: videoId(path, statSync(join(root, path)).size) });
    }
  }
  return found;
}

const ffmpeg = (...args) => run('ffmpeg', ['-hide_banner', '-nostdin', '-y', ...args], { maxBuffer: 1 << 26 });

export async function makePictures(file, id, out) {
  const { stdout } = await run('ffprobe', ['-v', 'error', '-select_streams', 'V:0', '-show_entries', 'stream=color_transfer:format=duration', '-of', 'json', file]);
  const info = JSON.parse(stdout);
  const stream = info.streams?.[0];
  if (!stream) throw new Error('no picture');
  const length = Number(info.format.duration) || 0;

  // HDR looks grey and washed out unless it is converted for ordinary pictures.
  const isHdr = ['smpte2084', 'arib-std-b67'].includes(stream.color_transfer);
  const colour = isHdr ? ['zscale=t=linear:npl=100', 'format=gbrpf32le', 'zscale=p=bt709', 'tonemap=hable:desat=0', 'zscale=t=bt709:m=bt709:r=tv'] : [];

  // Black bars would show on the cards, so find and remove them.
  const { stderr } = await ffmpeg('-ss', String(length * 0.35), '-i', file, '-map', '0:V:0', '-t', '10', '-vf', 'fps=2,cropdetect=round=2', '-f', 'null', '-');
  const crop = [...stderr.matchAll(/crop=(\d+:\d+:\d+:\d+)/g)].at(-1)?.[1];
  const cleanup = crop ? [`crop=${crop}`] : [];

  // Of three moments, the largest file has the most to see. Dark and empty scenes make small ones.
  const tries = [];
  for (const part of [0.2, 0.35, 0.5]) {
    const path = join(out, `${id}.${part}.tmp.jpg`);
    const size = 'scale=1280:720:force_original_aspect_ratio=decrease:force_divisible_by=2';
    await ffmpeg('-ss', String(length * part), '-i', file, '-map', '0:V:0', '-frames:v', '1', '-vf', ['thumbnail=40', ...cleanup, size, ...colour, 'format=yuvj420p'].join(), '-q:v', '3', path);
    if (existsSync(path)) tries.push({ part, path, size: statSync(path).size });
  }
  if (tries.length === 0) throw new Error('no picture');
  tries.sort((a, b) => b.size - a.size);

  const clip = join(out, `${id}.tmp.mp4`);
  const fill = 'scale=1280:720:force_original_aspect_ratio=increase:force_divisible_by=2,crop=1280:720,setsar=1';
  await ffmpeg('-ss', String(length * tries[0].part), '-i', file, '-map', '0:V:0', '-t', String(CLIP_SECONDS), '-an', '-sn', '-map_metadata', '-1', '-map_chapters', '-1',
    '-vf', [...cleanup, fill, ...colour, 'format=yuv420p'].join(), '-r', '24', '-c:v', 'libx264', '-profile:v', 'main', '-preset', 'veryfast', '-crf', '25', '-movflags', '+faststart', clip);
  renameSync(clip, join(out, `${id}_clip.mp4`));
  // Earlier versions made smaller clips under this name.
  rmSync(join(out, `${id}.mp4`), { force: true });
  // The still goes last, so a video counts as finished only when both exist.
  renameSync(tries[0].path, join(out, `${id}.jpg`));
}

export async function makeAll(root, log = console.log) {
  const videos = findVideos(root);
  const out = join(root, '_TVApp', 'pictures');
  log(`${videos.length} videos found.`);
  if (videos.length === 0) return { made: 0, failed: 0 };
  mkdirSync(out, { recursive: true });
  const clean = () => readdirSync(out).filter((n) => n.includes('.tmp.')).forEach((n) => rmSync(join(out, n)));
  clean();

  let made = 0;
  let failed = 0;
  for (const [i, { file, id }] of videos.entries()) {
    if (existsSync(join(out, `${id}.jpg`)) && existsSync(join(out, `${id}_clip.mp4`))) continue;
    const start = Date.now();
    // Numbers only, so this text can be shared without naming any video.
    try {
      await makePictures(file, id, out);
      made++;
      log(`${i + 1} of ${videos.length}: done in ${Math.round((Date.now() - start) / 1000)} s`);
    } catch {
      failed++;
      log(`${i + 1} of ${videos.length}: could not be read, skipped`);
    }
    clean();
  }
  log(`Finished. ${made} made, ${videos.length - made - failed} already there, ${failed} skipped.`);
  return { made, failed };
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  const root = driveFrom(process.argv[2]);
  if (!root) {
    console.error("Give the SSD's letter as shown in File Explorer, for example:  .\\pictures E");
    process.exitCode = 1;
  } else {
    try {
      await run('ffmpeg', ['-version']);
      await makeAll(root);
      console.log('Now eject the SSD and plug it back into the TV.');
    } catch (error) {
      console.error(error.code === 'ENOENT' ? 'ffmpeg is not installed.' : `Stopped: ${error.code ?? error.message}`);
      process.exitCode = 1;
    }
  }
}

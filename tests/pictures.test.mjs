// Runs the pictures command on a pretend drive with synthetic clips.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdirSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import test from 'node:test';
import { videoId } from '../scripts/drive.mjs';
import { findVideos, makeAll } from '../scripts/make-pictures.mjs';

const root = resolve('dist/pictures-test');
const ffmpeg = (...args) => execFileSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', ...args], { stdio: ['ignore', 'inherit', 'inherit'] });
const size = (file) => execFileSync('ffprobe', ['-v', 'error', '-show_entries', 'stream=width,height,codec_type', '-of', 'csv=p=0', file], { encoding: 'utf8' }).trim();

test('stills and clips for the TV', async () => {
  rmSync(root, { recursive: true, force: true });
  for (const folder of ['Movies/A Film (2020)', '_TVApp/test', '$RECYCLE.BIN']) mkdirSync(`${root}/${folder}`, { recursive: true });
  const encode = ['-c:v', 'libx264', '-preset', 'ultrafast', '-crf', '30'];
  const source = ['-f', 'lavfi', '-i', 'testsrc2=size=1280x544:rate=24:duration=60'];
  // A wide movie with black bars, an HDR one, a very short upright one, and a damaged one
  ffmpeg(...source, '-vf', 'pad=1280:720:0:88', ...encode, `${root}/Movies/A Film (2020)/a, film [x].mkv`);
  ffmpeg(...source, '-t', '30', '-vf', 'format=yuv420p10le,setparams=color_primaries=bt2020:color_trc=smpte2084:colorspace=bt2020nc:range=tv', ...encode, `${root}/hdr.mkv`);
  ffmpeg('-f', 'lavfi', '-i', 'testsrc2=size=360x640:rate=24:duration=1', ...encode, `${root}/short.mp4`);
  writeFileSync(`${root}/broken.mkv`, 'not a video');
  writeFileSync(`${root}/_TVApp/test/ours.mkv`, 'skipped');
  writeFileSync(`${root}/$RECYCLE.BIN/gone.mkv`, 'skipped');

  assert.equal(findVideos(root).length, 4);
  assert.deepEqual(await makeAll(root, () => {}), { made: 3, failed: 1 });
  const out = `${root}/_TVApp/pictures`;
  assert.equal(readdirSync(out).length, 6);

  const film = 'Movies/A Film (2020)/a, film [x].mkv';
  const id = videoId(film, statSync(`${root}/${film}`).size);
  const [width, height] = size(`${out}/${id}.jpg`).split(',').slice(1).map(Number);
  assert.ok(width === 1280 && height < 560, `black bars removed: ${width}x${height}`);
  assert.equal(size(`${out}/${id}_clip.mp4`), 'video,1280,720');
  assert.deepEqual(await makeAll(root, () => {}), { made: 0, failed: 1 });
});

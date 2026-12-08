// Creates small synthetic clips for the TV's test screen. It never reads personal media.
// Output: dist/ssd/_TVApp, and dist/ssd/HDR Test for the app itself. Copy them to the top level of the SSD.
import { execFileSync } from 'node:child_process';
import { copyFileSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { buildBif } from './bif.mjs';
import { addDolbyVision } from './dolby.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const out = join(root, 'dist', 'ssd', '_TVApp', 'test');
const spaced = join(out, 'Space Test (2024)');
const work = mkdtempSync(join(tmpdir(), 'home-cinema-'));
const samples = join(root, 'dist', 'ssd', 'HDR Test');
mkdirSync(spaced, { recursive: true });
mkdirSync(samples, { recursive: true });

const SECONDS = 120;
const ffmpeg = (...args) =>
  execFileSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', ...args], { stdio: 'inherit' });

const cue = (n) => `00:${String(Math.floor(n / 60)).padStart(2, '0')}:${String(n % 60).padStart(2, '0')}`;
function subtitles(text, vtt) {
  const mark = vtt ? '.' : ',';
  const cues = [];
  for (let t = 1; t < SECONDS - 4; t += 4) {
    cues.push(`${vtt ? '' : `${cues.length + 1}\n`}${cue(t)}${mark}000 --> ${cue(t + 3)}${mark}000\n${text}\n`);
  }
  return (vtt ? 'WEBVTT\n\n' : '') + cues.join('\n');
}

const label = (text, size) =>
  `drawtext=fontfile='C\\:/Windows/Fonts/segoeui.ttf':text='${text}':fontsize=${size}:fontcolor=white:` +
  `box=1:boxcolor=black@0.7:boxborderw=20:x=(w-tw)/2:y=h/6`;

try {
  const embedded = join(work, 'embedded.srt');
  writeFileSync(embedded, subtitles('EMBEDDED SUBTITLE', false));
  writeFileSync(join(out, 'sidecar.srt'), subtitles('SRT FILE SUBTITLE', false));
  writeFileSync(join(out, 'sidecar.vtt'), subtitles('VTT FILE SUBTITLE', true));

  console.log('Creating plain.mkv (two audio tones, subtitles inside)');
  ffmpeg(
    '-f', 'lavfi', '-i', `testsrc2=size=1920x1080:rate=24:duration=${SECONDS}`,
    '-f', 'lavfi', '-i', `sine=frequency=300:duration=${SECONDS}`,
    '-f', 'lavfi', '-i', `sine=frequency=900:duration=${SECONDS}`,
    '-i', embedded,
    '-map', '0:v', '-map', '1:a', '-map', '2:a', '-map', '3:s',
    '-vf', label('Home Cinema test clip', 56),
    '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '26', '-pix_fmt', 'yuv420p', '-g', '48',
    '-c:a', 'aac', '-ac', '2', '-af', 'volume=0.3', '-c:s', 'srt',
    '-metadata:s:a:0', 'language=eng', '-metadata:s:a:0', 'title=Low tone',
    '-metadata:s:a:1', 'language=spa', '-metadata:s:a:1', 'title=High tone',
    '-metadata:s:s:0', 'language=eng',
    join(out, 'plain.mkv'));
  copyFileSync(join(out, 'plain.mkv'), join(spaced, 'Space Test (2024).mkv'));

  console.log('Creating nosubs.mkv and its scrubbing thumbnails');
  ffmpeg('-i', join(out, 'plain.mkv'), '-map', '0:v', '-map', '0:a:0', '-c', 'copy', join(out, 'nosubs.mkv'));
  ffmpeg('-i', join(out, 'nosubs.mkv'), '-vf', 'fps=1/5,scale=320:180', '-q:v', '4', join(work, 'f%04d.jpg'));
  const frames = readdirSync(work).filter((f) => f.endsWith('.jpg')).sort().map((f) => readFileSync(join(work, f)));
  writeFileSync(join(out, 'nosubs.bif'), buildBif(frames, 5000));

  for (const [name, transfer, extra] of [
    ['hdr10', 'smpte2084', ':hdr10=1:master-display=G(13250,34500)B(7500,3000)R(34000,16000)WP(15635,16450)L(10000000,1):max-cll=1000,400'],
    ['hlg', 'arib-std-b67', ''],
  ]) {
    console.log(`Creating ${name}.mkv (4K, 10-bit HEVC)`);
    ffmpeg(
      '-f', 'lavfi', '-i', 'testsrc2=size=3840x2160:rate=24:duration=30',
      '-f', 'lavfi', '-i', 'sine=frequency=300:duration=30',
      '-vf', `${label(`${name.toUpperCase()} test clip`, 110)},format=yuv420p10le,` +
        `setparams=color_primaries=bt2020:color_trc=${transfer}:colorspace=bt2020nc:range=tv`,
      '-c:v', 'libx265', '-preset', 'ultrafast', '-crf', '28',
      '-x265-params', `log-level=error:repeat-headers=1:colorprim=bt2020:transfer=${transfer}:colormatrix=bt2020nc:range=limited${extra}`,
      '-c:a', 'aac', '-ac', '2', '-af', 'volume=0.3',
      join(out, `${name}.mkv`));
  }

  // The names say nothing about HDR, so the app has to find it inside the files.
  console.log('Creating the clips in HDR Test');
  const remux = (from, to) => ffmpeg('-i', join(out, from), '-c', 'copy', '-tag:v', 'hvc1', to);
  remux('hdr10.mkv', join(samples, 'Sample 1.mp4'));
  remux('hlg.mkv', join(samples, 'Sample 2.mov'));
  const hdr10 = readFileSync(join(samples, 'Sample 1.mp4'));
  writeFileSync(join(samples, 'Sample 3.mp4'), addDolbyVision(hdr10, 8, 1));
  writeFileSync(join(samples, 'Sample 4.mp4'), addDolbyVision(hdr10, 5, 0));
  // TVs don't normally play ProRes, so this one should show the player's message.
  ffmpeg('-f', 'lavfi', '-i', 'testsrc2=size=1280x720:rate=24:duration=5', '-c:v', 'prores_ks', join(samples, 'Sample 5.mov'));
} finally {
  rmSync(work, { recursive: true, force: true });
}
console.log('\nDone. Copy the folder dist\\ssd\\_TVApp to the top level of your SSD.');

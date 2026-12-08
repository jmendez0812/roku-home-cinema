// Makes small MKV files with ffmpeg and checks what the app reads from them. Never uses personal media.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import test from 'node:test';

const root = resolve('dist/mkv-test');
const ffmpeg = (...args) => execFileSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', ...args], { stdio: ['ignore', 'inherit', 'inherit'] });

test('details inside MKV files', () => {
  rmSync(root, { recursive: true, force: true });
  mkdirSync(root, { recursive: true });
  writeFileSync(`${root}/s.srt`, '1\n00:00:00,000 --> 00:00:02,000\nHello\n');
  const picture = (size) => ['-f', 'lavfi', '-i', `testsrc=size=${size}:rate=5:duration=65`];
  const x264 = ['-c:v', 'libx264', '-preset', 'ultrafast', '-crf', '45'];
  ffmpeg(...picture('1920x800'), '-f', 'lavfi', '-i', 'anoisesrc=d=65:a=0.1', '-i', `${root}/s.srt`,
    '-map', '0', '-map', '1', '-map', '1', '-map', '2', ...x264, '-c:a', 'ac3', '-ac:a:0', '6', '-ac:a:1', '2',
    '-metadata:s:a:0', 'language=eng', '-metadata:s:a:1', 'language=spa', '-metadata:s:s:0', 'language=fre', `${root}/plain.mkv`);
  ffmpeg(...picture('3840x1600'), ...x264, '-t', '2', '-vf', 'format=yuv420p10le,setparams=color_primaries=bt2020:color_trc=smpte2084:colorspace=bt2020nc', `${root}/hdr.mkv`);
  ffmpeg(...picture('640x360'), ...x264, '-t', '2', '-live', '1', `${root}/live.mkv`);
  writeFileSync(`${root}/broken.mkv`, readFileSync(`${root}/plain.mkv`).subarray(0, 200));
  writeFileSync(`${root}/text.mkv`, 'This is not a video. '.repeat(50));

  const output = execFileSync(process.execPath, [resolve('node_modules/@rokucommunity/brs/bin/cli.js'), '--root', root,
    ...['source/mkv.brs', 'source/tracks.brs', 'source/fileinfo.brs', 'tests/mkv.brs'].map((f) => resolve(f))], { encoding: 'utf8', cwd: root });
  const results = {};
  for (const line of output.split('\n').filter((l) => l.startsWith('{'))) {
    const result = JSON.parse(line);
    results[result.name] = result;
  }
  const lower = (o) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k.toLowerCase(), v]));
  assert.ok(results.plain?.info, output);
  assert.deepEqual(lower(results.plain.fields), { lengthseconds: 65, hdrtext: '', audiotext: 'English 5.1, Spanish', subtitletext: 'French', qualitytext: '1080p' });
  assert.equal(lower(results.hdr.fields).hdrtext, 'HDR10');
  assert.equal(lower(results.hdr.fields).qualitytext, '4K');
  assert.equal(lower(results.live.fields).qualitytext, 'SD');
  assert.equal(results.broken.info, undefined);
  assert.equal(results.text.info, undefined);
});

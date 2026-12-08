// Makes small MKV and MP4 files with ffmpeg and checks what the app reads from them. Never uses personal media.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import test from 'node:test';
import { addDolbyVision } from '../scripts/dolby.mjs';

const root = resolve('dist/mkv-test');
const ffmpeg = (...args) => execFileSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', ...args], { stdio: ['ignore', 'inherit', 'inherit'] });

test('details inside MKV and MP4 files', () => {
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

  const sound = ['-f', 'lavfi', '-i', 'anoisesrc=d=65:a=0.1'];
  const x265 = (transfer) => ['-c:v', 'libx265', '-preset', 'ultrafast', '-x265-params', 'log-level=error', '-tag:v', 'hvc1', '-t', '2',
    '-vf', `format=yuv420p10le,setparams=color_primaries=bt2020:color_trc=${transfer}:colorspace=bt2020nc`];
  ffmpeg(...picture('1920x800'), ...sound, '-map', '0', '-map', '1', '-map', '1', ...x264, '-c:a:0', 'ac3', '-ac:a:0', '6', '-c:a:1', 'eac3', '-ac:a:1', '6',
    '-metadata:s:a:0', 'language=eng', '-metadata:s:a:1', 'language=spa', `${root}/film.mp4`);
  ffmpeg(...picture('640x360'), ...sound, ...x265('arib-std-b67'), '-c:a', 'aac', '-ac', '2', `${root}/hlg.mov`);
  ffmpeg(...picture('3840x2160'), ...x265('smpte2084'), `${root}/hdr.mp4`);
  ffmpeg('-i', `${root}/hdr.mp4`, '-c', 'copy', '-movflags', '+faststart', `${root}/front.mp4`);
  const hdr = readFileSync(`${root}/hdr.mp4`);
  writeFileSync(`${root}/dolby.mp4`, addDolbyVision(hdr, 8, 1));
  writeFileSync(`${root}/only.mp4`, addDolbyVision(hdr, 5, 0));
  ffmpeg('-i', `${root}/dolby.mp4`, '-c', 'copy', '-strict', 'unofficial', `${root}/dolby.mkv`);
  writeFileSync(`${root}/broken.mp4`, hdr.subarray(0, hdr.length - 300));
  writeFileSync(`${root}/text.mp4`, 'This is not a video. '.repeat(50));

  const output = execFileSync(process.execPath, [resolve('node_modules/@rokucommunity/brs/bin/cli.js'), '--root', root,
    ...['source/mkv.brs', 'source/mp4.brs', 'source/tracks.brs', 'source/fileinfo.brs', 'tests/mkv.brs'].map((f) => resolve(f))], { encoding: 'utf8', cwd: root });
  const results = {};
  for (const line of output.split('\n').filter((l) => l.startsWith('{'))) {
    const result = JSON.parse(line);
    results[result.name] = result;
  }
  const lower = (o) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k.toLowerCase(), v]));
  assert.ok(results['plain.mkv']?.info, output);
  assert.deepEqual(lower(results['plain.mkv'].fields), { lengthseconds: 65, hdrtext: '', picturenote: '', formattext: 'H.264 video and AC3 audio', audiotext: 'English 5.1, Spanish', subtitletext: 'French', qualitytext: '1080p' });
  assert.equal(lower(results['hdr.mkv'].fields).hdrtext, 'HDR10');
  assert.equal(lower(results['hdr.mkv'].fields).qualitytext, '4K');
  assert.equal(lower(results['live.mkv'].fields).qualitytext, 'SD');
  assert.deepEqual(lower(results['film.mp4'].fields), { lengthseconds: 65, hdrtext: '', picturenote: '', formattext: 'H.264 video and AC3 audio', audiotext: 'English 5.1, Spanish 5.1', subtitletext: '', qualitytext: '1080p' });
  assert.equal(lower(results['hlg.mov'].fields).hdrtext, 'HLG');
  assert.equal(lower(results['hlg.mov'].fields).audiotext, 'Stereo');
  assert.equal(lower(results['front.mp4'].fields).hdrtext, 'HDR10');
  assert.equal(lower(results['front.mp4'].fields).qualitytext, '4K');
  for (const name of ['dolby.mp4', 'dolby.mkv']) {
    assert.equal(lower(results[name].fields).hdrtext, 'Dolby Vision', name);
    assert.match(lower(results[name].fields).picturenote, /play in HDR10/, name);
  }
  assert.match(lower(results['only.mp4'].fields).picturenote, /colours may look wrong/);
  for (const name of ['broken.mkv', 'text.mkv', 'text.mp4']) assert.equal(results[name].info, undefined, name);
});

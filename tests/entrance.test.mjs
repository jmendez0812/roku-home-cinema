// Fits synthetic clips into the entrance.
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdirSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import test from 'node:test';
import { fitEntrance } from '../scripts/entrance.mjs';

const root = resolve('dist/entrance-test');
const ffmpeg = (...args) => execFileSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', ...args]);

test('any clip becomes the entrance', async () => {
  rmSync(root, { recursive: true, force: true });
  mkdirSync(root, { recursive: true });
  // Square and silent, then wide, too long and with sound
  ffmpeg('-f', 'lavfi', '-i', 'testsrc2=size=720x720:rate=24:duration=5', '-pix_fmt', 'yuv420p', `${root}/a.mp4`);
  ffmpeg('-f', 'lavfi', '-i', 'testsrc2=size=1280x720:rate=24:duration=12', '-f', 'lavfi', '-i', 'sine=duration=12', '-pix_fmt', 'yuv420p', `${root}/b.mp4`);
  for (const [name, seconds, hasSound] of [['a', 6.7, false], ['b', 11.2, true]]) {
    const made = await fitEntrance(`${root}/${name}.mp4`, `${root}/out`);
    assert.equal(made.hasSound, hasSound);
    const info = JSON.parse(execFileSync('ffprobe', ['-v', 'error', '-show_streams', '-show_format', '-of', 'json', `${root}/out/entrance.mp4`], { encoding: 'utf8' }));
    const [video, audio] = info.streams;
    assert.deepEqual([video.codec_name, video.width, video.height, video.pix_fmt, audio.codec_name], ['h264', 1920, 1080, 'yuv420p', 'aac']);
    assert.ok(Math.abs(video.duration - seconds) < 0.15 && Math.abs(audio.duration - seconds) < 0.15, `${video.duration} ${audio.duration}`);
    assert.equal(made.isSlowed, name === 'a');
    const volume = spawnSync('ffmpeg', ['-hide_banner', '-i', `${root}/out/entrance.mp4`, '-vn', '-af', 'volumedetect', '-f', 'null', '-'], { encoding: 'utf8' }).stderr;
    const loudest = Number(volume.match(/max_volume: (\S+)/)[1]);
    assert.ok(loudest > -25 && loudest < -0.5, volume);
    // The logo's part is dark
    const pixel = execFileSync('ffmpeg', ['-v', 'error', '-ss', String(seconds - 1), '-i', `${root}/out/entrance.mp4`, '-frames:v', '1', '-vf', 'scale=1:1', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-']);
    assert.ok(Math.max(...pixel) < 16, [...pixel].join());
  }
  writeFileSync(`${root}/broken.mp4`, 'not a video');
  await assert.rejects(fitEntrance(`${root}/broken.mp4`, `${root}/out`));
  assert.deepEqual(readdirSync(`${root}/out`), ['entrance.mp4']);
});

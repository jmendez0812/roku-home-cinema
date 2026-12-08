// Copies synthetic photos on a pretend drive.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readdirSync, readFileSync, rmSync, statSync, utimesSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import test from 'node:test';
import { albumId } from '../scripts/drive.mjs';
import { copyPhotos } from '../scripts/make-photos.mjs';

const root = resolve('dist/photos-test');
const draw = (size, name) => execFileSync('ffmpeg', ['-v', 'error', '-nostdin', '-y', '-f', 'lavfi', '-i', `testsrc=s=${size}`, '-frames:v', '1', '-update', '1', name]);
const size = (file) => execFileSync('ffprobe', ['-v', 'error', '-show_entries', 'stream=width,height', '-of', 'csv=p=0', file], { encoding: 'utf8' }).trim();

// Marks a photo as taken with the phone on its side, as phones do.
function turn(from, to) {
  const jpeg = readFileSync(from);
  const exif = Buffer.concat([Buffer.from('Exif\0\0'), Buffer.from('4d4d002a00000008000101120003000000010006000000000000', 'hex')]);
  const length = Buffer.alloc(2);
  length.writeUInt16BE(exif.length + 2);
  writeFileSync(to, Buffer.concat([jpeg.subarray(0, 2), Buffer.from('ffe1', 'hex'), length, exif, jpeg.subarray(2)]));
}

test('photo copies for the TV', async () => {
  rmSync(root, { recursive: true, force: true });
  for (const folder of ['Photos/Trip', 'Movies/Film', 'App/icons', 'Empty']) mkdirSync(`${root}/${folder}`, { recursive: true });
  const trip = `${root}/Photos/Trip`;
  draw('4000x3000', `${root}/wide.jpg`);
  turn(`${root}/wide.jpg`, `${trip}/phone.JPG`);
  draw('300x200', `${trip}/tiny.png`);
  writeFileSync(`${trip}/100%02d é.jpg`, readFileSync(`${root}/wide.jpg`));
  writeFileSync(`${trip}/broken.jpg`, 'not a photo');
  for (const file of ['Movies/Film/poster.jpg', 'App/code.dll', 'App/icons/icon.png', 'Photos/Trip/._phone.JPG']) writeFileSync(`${root}/${file}`, 'skipped');

  const before = readFileSync(`${trip}/phone.JPG`);
  assert.deepEqual(await copyPhotos(root, () => {}), { made: 4, failed: 1 });
  const out = `${root}/_TVApp/photos`;
  const copies = `${out}/${albumId('Photos/Trip/')}`;
  assert.deepEqual(readdirSync(out).sort(), [albumId(''), albumId('Photos/Trip/')].sort());
  assert.equal(size(`${copies}/large/phone.JPG.jpg`), '810,1080');
  assert.equal(size(`${copies}/small/phone.JPG.jpg`), '264,264');
  assert.equal(size(`${copies}/large/tiny.png.jpg`), '300,200');
  assert.ok(existsSync(`${copies}/small/100%02d é.jpg.jpg`));
  assert.ok(!readFileSync(`${copies}/large/phone.JPG.jpg`).includes('Exif'), 'no details kept, or the TV could turn it twice');
  assert.deepEqual(readFileSync(`${trip}/phone.JPG`), before);

  // Only what changed is done again, and copies of deleted photos go.
  assert.deepEqual(await copyPhotos(root, () => {}), { made: 0, failed: 1 });
  utimesSync(`${trip}/tiny.png`, new Date(2001, 1, 1), new Date(2001, 1, 1));
  rmSync(`${trip}/phone.JPG`);
  rmSync(`${root}/wide.jpg`);
  assert.deepEqual(await copyPhotos(root, () => {}), { made: 1, failed: 1 });
  assert.deepEqual(readdirSync(out), [albumId('Photos/Trip/')]);
  assert.ok(!existsSync(`${copies}/large/phone.JPG.jpg`) && !existsSync(`${copies}/small/phone.JPG.jpg`));
  assert.equal(statSync(`${trip}/broken.jpg`).size, 11);
});

import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import test from 'node:test';
import { buildBif } from '../scripts/bif.mjs';

for (const [name, script] of [['file rules and drive scan', 'scanner'], ['titles, artwork and rows', 'library'], ['watch progress and tracks', 'playback'], ['moving between cards', 'rows'], ['search, sorting and filters', 'lists'], ['photo grid', 'photos']]) {
  test(name, () => {
  const output = execFileSync(
    process.execPath,
    ['node_modules/@rokucommunity/brs/bin/cli.js', 'source/media.brs', 'source/scanner.brs', 'source/library.brs', 'source/progress.brs', 'source/tracks.brs', 'source/rows.brs', 'source/itemtext.brs', 'source/fileinfo.brs', 'source/lists.brs', 'source/playback.brs', 'source/photos.brs', 'source/entrance.brs', 'source/beforemovie.brs', 'source/roulette.brs', 'source/collection.brs', `tests/${script}.brs`],
    { encoding: 'utf8' });
  assert.ok(!output.includes('NOT OK'), output);
  assert.ok(output.includes('FINISHED'), output);
  });
}

test('BIF index points at each frame', () => {
  const frames = [Buffer.from('first'), Buffer.from('second!')];
  const bif = buildBif(frames, 5000);
  assert.equal(bif.subarray(1, 4).toString(), 'BIF');
  assert.equal(bif.readUInt32LE(12), 2);
  assert.equal(bif.readUInt32LE(16), 5000);
  frames.forEach((frame, i) => {
    const start = bif.readUInt32LE(64 + i * 8 + 4);
    const end = bif.readUInt32LE(64 + (i + 1) * 8 + 4);
    assert.deepEqual(bif.subarray(start, end), frame);
  });
  assert.equal(bif.readUInt32LE(64 + 2 * 8), 0xffffffff);
});

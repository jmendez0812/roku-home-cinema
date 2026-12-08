// Labels a synthetic HDR10 clip as Dolby Vision, for testing. The picture itself stays HDR10.
// The MP4's description (moov) must come after the movie, as ffmpeg writes it, so nothing else has to move.
export function addDolbyVision(mp4, profile, match) {
  const level = 6;
  const config = Buffer.alloc(32);
  config.writeUInt32BE(32, 0);
  config.write(profile > 7 ? 'dvvC' : 'dvcC', 4, 'latin1');
  config[8] = 1;
  // Profile, level, then three flags: metadata yes, enhancement layer no, base layer yes
  config.writeUInt16BE((profile << 9) | (level << 3) | 0b101, 10);
  config[12] = match << 4;

  const parents = [];
  let start = 0;
  let end = mp4.length;
  for (const kind of ['moov', 'trak', 'mdia', 'minf', 'stbl', 'stsd', 'hvc1']) {
    while (mp4.toString('latin1', start + 4, start + 8) !== kind) {
      const size = mp4.readUInt32BE(start);
      if (size < 8 || start + size >= end) throw new Error(`No ${kind} in this file`);
      start += size;
    }
    parents.push(start);
    end = start + mp4.readUInt32BE(start);
    if (kind === 'moov' && end !== mp4.length) throw new Error('The description must be at the end');
    // The sample list has a short header of its own.
    start += kind === 'stsd' ? 16 : 8;
  }
  const result = Buffer.concat([mp4.subarray(0, end), config, mp4.subarray(end)]);
  for (const at of parents) result.writeUInt32BE(result.readUInt32BE(at) + config.length, at);
  return result;
}

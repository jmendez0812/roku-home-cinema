// Packs JPEG frames into Roku's BIF format (the thumbnails shown while scrubbing).
// Layout: 64-byte header, an index of [frame number, byte offset] pairs, then the JPEGs.
export function buildBif(frames, intervalMs) {
  const headerSize = 64;
  const indexSize = (frames.length + 1) * 8;
  const header = Buffer.alloc(headerSize);
  Buffer.from([0x89, 0x42, 0x49, 0x46, 0x0d, 0x0a, 0x1a, 0x0a]).copy(header);
  header.writeUInt32LE(0, 8); // format version
  header.writeUInt32LE(frames.length, 12);
  header.writeUInt32LE(intervalMs, 16);

  const index = Buffer.alloc(indexSize);
  let offset = headerSize + indexSize;
  frames.forEach((frame, i) => {
    index.writeUInt32LE(i, i * 8);
    index.writeUInt32LE(offset, i * 8 + 4);
    offset += frame.length;
  });
  index.writeUInt32LE(0xffffffff, frames.length * 8);
  index.writeUInt32LE(offset, frames.length * 8 + 4);
  return Buffer.concat([header, index, ...frames]);
}

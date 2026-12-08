// Shared by the commands that prepare the SSD on the PC.
import { execFile } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync } from 'node:fs';
import { promisify } from 'node:util';

export const run = promisify(execFile);

export const ffmpeg = (...args) => run('ffmpeg', ['-hide_banner', '-nostdin', '-y', ...args], { maxBuffer: 1 << 26 });

// The same folders the TV app skips, in source/media.brs
export const SKIPPED = /^([.$].*|_tvapp|system volume information|recycler|found\.000)$/i;

// Must match shortId in components/ScanTask.brs.
const shortId = (text) => createHash('md5').update(text).digest('hex').slice(0, 12);
export const videoId = (path, size) => shortId(`${path}|${size}`);
// folder: "" for the top of the drive, otherwise like "Photos/2024/"
export const albumId = (folder) => shortId(`photos|${folder}`);

// "E", "E:" or "E:\\" becomes "E:\\". Anything else, or the Windows drive, becomes null.
export function driveFrom(text = '') {
  const letter = /^([a-z]):?[\\/]?$/i.exec(text)?.[1]?.toUpperCase();
  return letter && letter !== 'C' && existsSync(`${letter}:\\`) ? `${letter}:\\` : null;
}

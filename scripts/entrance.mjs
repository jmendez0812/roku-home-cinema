// Fits a clip of the theater entrance into the app, as videos/entrance.mp4. The clip itself is only read.
// Usage: .\entrance "C:\Users\you\Downloads\clip.mp4"     then .\deploy
import { existsSync, mkdirSync, renameSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { ffmpeg, run } from './drive.mjs';
import { entranceSound } from './entrance-sound.mjs';

const LONGEST = 10;
// A shorter silent clip is slowed down towards this, with new frames drawn in between so it stays smooth
const UNHURRIED = 5.5;
const SLOWEST = 1.5;
// The picture fades for FADE seconds, then stays dark for DARK. Together that is when the app shows its logo:
// see LogoIsDue in source/entrance.brs.
const FADE = 0.8;
const DARK = 1.2;

export async function fitEntrance(file, out) {
  const { stdout } = await run('ffprobe', ['-v', 'error', '-show_entries', 'stream=codec_type:format=duration', '-of', 'json', file]);
  const info = JSON.parse(stdout);
  const has = (kind) => (info.streams ?? []).some((s) => s.codec_type === kind);
  const found = Number(info.format?.duration) || 0;
  if (!has('video') || found < 2) throw new Error('it needs a picture and at least 2 seconds.');

  const hasSound = has('audio');
  const slow = hasSound ? 1 : Math.min(SLOWEST, Math.max(1, UNHURRIED / found));
  const length = Math.min(found * slow, LONGEST);
  const total = length + DARK;
  const picture = [
    // Drawing frames loses the last few, so some copies of the last one are added first
    ...(slow > 1 ? ['tpad=stop_mode=clone:stop=4', `setpts=${slow}*PTS`, 'minterpolate=fps=30:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:vsbmc=1'] : []),
    'scale=1920:1080:force_original_aspect_ratio=increase:force_divisible_by=2:flags=lanczos', 'crop=1920:1080', 'setsar=1', 'fps=30',
    `trim=duration=${length}`, 'fade=t=in:d=0.3:color=0x050608', `fade=t=out:st=${length - FADE}:d=${FADE}:color=0x050608`,
    `tpad=stop_mode=add:stop_duration=${DARK}:color=0x050608`, 'format=yuv420p',
  ].join();
  const ownSound = `loudnorm=I=-20:TP=-2,aresample=48000,apad,atrim=duration=${total},afade=t=in:d=0.2,afade=t=out:st=${length - FADE}:d=${FADE + DARK}`;

  mkdirSync(out, { recursive: true });
  const temporary = join(out, 'entrance.tmp.mp4');
  const madeSound = join(out, 'entrance.tmp.wav');
  try {
    if (!hasSound) writeFileSync(madeSound, entranceSound(total, length * 0.3, length - FADE));
    await ffmpeg('-i', file, ...(hasSound ? [] : ['-i', madeSound]), '-map', '0:V:0', '-map', hasSound ? '0:a:0' : '1:a:0', '-t', String(total),
      '-vf', picture, '-af', hasSound ? ownSound : 'aecho=0.9:0.8:70|130|210:0.25|0.18|0.12,volume=6dB', '-map_metadata', '-1', '-map_chapters', '-1',
      '-c:v', 'libx264', '-profile:v', 'high', '-level', '4.1', '-preset', 'slow', '-crf', '21', '-maxrate', '8M', '-bufsize', '8M',
      '-c:a', 'aac', '-b:a', '192k', '-ac', '2', '-movflags', '+faststart', temporary);
    renameSync(temporary, join(out, 'entrance.mp4'));
  } finally {
    rmSync(temporary, { force: true });
    rmSync(madeSound, { force: true });
  }
  return { seconds: total, isCut: found > LONGEST, isSlowed: slow > 1, hasSound, size: statSync(join(out, 'entrance.mp4')).size };
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  const file = process.argv[2];
  if (!file || !existsSync(file) || !statSync(file).isFile()) {
    console.error('Give the clip, in quotes, for example:  .\\entrance "C:\\Users\\you\\Downloads\\clip.mp4"');
    process.exitCode = 1;
  } else {
    try {
      console.log('Fitting the clip. This can take a minute or two...');
      const made = await fitEntrance(file, fileURLToPath(new URL('../videos', import.meta.url)));
      console.log(`Entrance ready: ${made.seconds.toFixed(1)} seconds, ${(made.size / 1e6).toFixed(1)} MB.`);
      if (!made.hasSound) console.log('The clip is silent, so a sound was made for it.');
      if (made.isSlowed) console.log('The clip is short, so it was slowed down a little.');
      if (made.isCut) console.log(`Only the first ${LONGEST} seconds were used.`);
      console.log('Now run .\\deploy -Logs');
    } catch (error) {
      console.error(error.code === 'ENOENT' ? 'ffmpeg is not installed.' : `The clip could not be used: ${error.message.split('\n')[0]}`);
      process.exitCode = 1;
    }
  }
}

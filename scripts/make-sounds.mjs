// Makes the app's sounds in sounds/: the shows before a movie, the roulette and the gallery's music.
// Everything is calculated here; no recordings are used. The music is turned into an MP3 with ffmpeg.
// Only needed when a sound changes. Lengths must match components/BeforeMovie.brs and source/roulette.brs.
// Usage: node scripts/make-sounds.mjs
import { execFileSync } from 'node:child_process';
import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const RATE = 44100;
const TAU = Math.PI * 2;
const clamp = (x) => Math.min(1, Math.max(0, x));
const note = (name) => 440 * 2 ** (({ C: -9, D: -7, E: -5, F: -4, G: -2, A: 0, B: 2 })[name[0]] / 12 + (name.includes('#') ? 1 / 12 : 0) + Number(name.at(-1)) - 4);

// The same noise every time, so the files only change when the code does
function noise(seed) {
  let state = seed;
  return () => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
    return state / 2 ** 31 - 1;
  };
}

class Track {
  constructor(seconds, seed = 1) {
    this.samples = new Float64Array(Math.round(seconds * RATE));
    this.random = noise(seed);
  }

  // Adds sound(local time) from start for length seconds
  add(start, length, sound) {
    const first = Math.max(0, Math.round(start * RATE));
    const last = Math.min(this.samples.length, Math.round((start + length) * RATE));
    for (let i = first; i < last; i++) this.samples[i] += sound(i / RATE - start);
  }

  // A tone with a few harmonics, a quick attack and an exponential fade
  tone(start, length, hz, level, { attack = 0.005, fade = 3, harmonics = [1], detune = 0, slide = 0 } = {}) {
    let phase = 0;
    this.add(start, length, (t) => {
      const pitch = hz * (1 + slide * Math.exp(-t * 25));
      phase += pitch / RATE;
      let x = 0;
      harmonics.forEach((h, n) => {
        x += h * Math.sin(TAU * phase * (n + 1));
        if (detune) x += h * Math.sin(TAU * phase * (n + 1) * (1 + detune));
      });
      return x * level * clamp(t / attack) * Math.exp(-t * fade) * clamp((length - t) / 0.05);
    });
  }

  // Filtered noise, falling off steeply outside low to high. shape(t) gives the loudness over time.
  hiss(start, length, low, high, level, shape) {
    const a = 1 - Math.exp((-TAU * high) / RATE), b = 1 - Math.exp((-TAU * low) / RATE);
    let fast = 0, smooth = 0, slow = 0;
    this.add(start, length, (t) => {
      const n = this.random();
      fast += a * (n - fast);
      smooth += a * (fast - smooth);
      slow += b * (smooth - slow);
      return (smooth - slow) * level * shape(t);
    });
  }

  // A soft low thump
  thump(start, hz, level, fade = 12) {
    this.tone(start, 1.2, hz, level, { attack: 0.002, fade, slide: 1.2 });
  }

  // A warm chord that grows and dies away
  pad(start, length, notes, level, rise, release) {
    for (const name of notes) {
      const hz = note(name);
      let phase = 0;
      this.add(start, length, (t) => {
        phase += hz / RATE;
        const loud = clamp(t / rise) ** 2 * clamp((length - t) / release);
        let x = 0;
        for (let h = 1; h <= 5; h++) x += (Math.sin(TAU * phase * h) + Math.sin(TAU * phase * h * 1.004)) / (h * h);
        return x * level * loud;
      });
    }
  }

  // A bell: tones that aren't quite harmonic, the high ones fading first
  bell(start, hz, level, length = 1.8) {
    [[1, 1, 2.2], [2.01, 0.5, 3.4], [2.76, 0.35, 4.5], [5.4, 0.15, 7]].forEach(([ratio, loud, fade]) => {
      this.tone(start, length, hz * ratio, level * loud, { attack: 0.002, fade });
    });
  }

  // Small rooms of echoes, for depth
  room(mix, delays = [0.031, 0.047, 0.071, 0.113], feedback = 0.45) {
    const dry = Float64Array.from(this.samples);
    for (const delay of delays) {
      const gap = Math.round(delay * RATE);
      const echo = new Float64Array(dry.length);
      for (let i = gap; i < dry.length; i++) echo[i] = dry[i - gap] + echo[i - gap] * feedback;
      for (let i = 0; i < dry.length; i++) this.samples[i] += (echo[i] * mix) / delays.length;
    }
  }

  // 16-bit mono WAV, loudest point at -3 dB unless peak says otherwise, faded at the end
  wav(fadeOut = 0.4, peak = 0.708) {
    const s = this.samples;
    const tail = Math.round(fadeOut * RATE);
    for (let i = 0; i < tail; i++) s[s.length - 1 - i] *= i / tail;
    let loudest = 1e-9;
    for (const x of s) loudest = Math.max(loudest, Math.abs(x));
    const file = Buffer.alloc(44 + s.length * 2);
    file.write('RIFF', 0);
    file.writeUInt32LE(36 + s.length * 2, 4);
    file.write('WAVEfmt ', 8);
    file.writeUInt32LE(16, 16);
    file.writeUInt16LE(1, 20);
    file.writeUInt16LE(1, 22);
    file.writeUInt32LE(RATE, 24);
    file.writeUInt32LE(RATE * 2, 28);
    file.writeUInt16LE(2, 32);
    file.writeUInt16LE(16, 34);
    file.write('data', 36);
    file.writeUInt32LE(s.length * 2, 40);
    for (let i = 0; i < s.length; i++) file.writeInt16LE(Math.round((s[i] / loudest) * peak * 32767), 44 + i * 2);
    return file;
  }
}

// Logo and sound, 5.5 s: a low rumble grows into a warm chord that blooms when the logo is complete (2.6 s)
function logo() {
  const track = new Track(5.5, 2);
  track.hiss(0.2, 2.6, 25, 110, 1.6, (t) => clamp(t / 2.4) ** 2.5);
  track.pad(0.3, 5.2, ['D2', 'A2', 'D3', 'F#3', 'A3'], 0.05, 2.3, 2.4);
  track.thump(2.6, 55, 0.9, 2.2);
  track.pad(2.6, 2.9, ['D4', 'F#4', 'A4', 'D5'], 0.035, 0.08, 2.6);
  track.bell(2.6, note('D5'), 0.12, 2.9);
  track.bell(2.75, note('A5'), 0.07, 2.7);
  track.hiss(2.55, 1.2, 2000, 9000, 0.25, (t) => Math.exp(-t * 4));
  track.room(0.55);
  return track.wav(0.9);
}

// Countdowns, 5.6 s: one sound each second from 0 to 4, and an ending at 5
function modern() {
  const track = new Track(5.6, 3);
  for (let k = 0; k < 5; k++) {
    track.hiss(k, 0.02, 2500, 9000, 0.6, (t) => Math.exp(-t * 300));
    track.tone(k, 0.25, 1046.5, 0.18, { fade: 22, harmonics: [1, 0.2] });
  }
  track.thump(5, 48, 0.8, 4);
  track.pad(4.6, 1, ['D3', 'A3', 'D4'], 0.03, 0.4, 0.5);
  track.room(0.15, [0.043, 0.079], 0.25);
  return track.wav(0.3);
}

function vintage() {
  const track = new Track(5.6, 4);
  // The projector: 24 clicks a second, uneven, with a motor hum
  for (let c = 0; c < 5.4 * 24; c++) {
    const at = c / 24 + track.random() * 0.004;
    track.hiss(at, 0.012, 900, 4500, 0.35 + Math.abs(track.random()) * 0.25, (t) => Math.exp(-t * 400));
  }
  track.add(0, 5.6, (t) => (Math.sin(TAU * 50 * t) * 0.03 + Math.sin(TAU * 100 * t) * 0.02) * clamp(t / 0.3));
  track.hiss(0, 5.6, 300, 6000, 0.05, () => 1);
  for (let k = 0; k < 5; k++) track.tone(k + 0.02, 0.09, 1000, 0.22, { fade: 6, attack: 0.002 });
  track.tone(5, 0.5, 1000, 0.25, { fade: 9, attack: 0.002 });
  return track.wav(0.25);
}

function luxury() {
  const track = new Track(5.6, 5);
  ['D5', 'C#5', 'B4', 'A4', 'F#4'].forEach((name, k) => track.bell(k, note(name), 0.16, 1.4));
  track.pad(3.2, 2.4, ['D3', 'A3', 'D4', 'F#4', 'A4'], 0.03, 1.7, 0.7);
  track.thump(5, 62, 0.6, 3);
  track.hiss(0, 5.6, 40, 140, 0.4, (t) => 0.3 + 0.7 * clamp((t - 3) / 2));
  track.room(0.6, [0.041, 0.067, 0.097, 0.149], 0.55);
  return track.wav(0.35);
}

function nova() {
  const track = new Track(5.6, 6);
  for (let k = 0; k < 5; k++) {
    track.tone(k, 0.3, 880, 0.14, { fade: 14, slide: 0.9, harmonics: [1, 0.3], detune: 0.006 });
    track.thump(k, 70, 0.35, 16);
  }
  // A sweep that rises towards the end
  let phase = 0;
  track.add(2.5, 2.6, (t) => {
    phase += (200 + 2200 * (t / 2.6) ** 2) / RATE;
    return Math.sin(TAU * phase) * 0.03 * (t / 2.6) ** 2;
  });
  track.hiss(2.5, 2.6, 800, 6000, 0.25, (t) => (t / 2.6) ** 3);
  track.thump(5, 45, 0.9, 3);
  track.pad(5, 0.6, ['D3', 'A3', 'D4', 'A4'], 0.04, 0.02, 0.5);
  track.room(0.3, [0.037, 0.061, 0.089], 0.3);
  return track.wav(0.3);
}

// Theater doors, 4.8 s: the latch at 0.8, the doors from 1.0 to 3.4, light and a chord as they open
function doors() {
  const track = new Track(4.8, 7);
  track.hiss(0.8, 0.08, 300, 2500, 0.9, (t) => Math.exp(-t * 60));
  track.thump(0.8, 120, 0.4, 25);
  track.thump(0.86, 90, 0.3, 25);
  track.hiss(1, 2.6, 30, 220, 1.8, (t) => Math.sin(Math.PI * clamp(t / 2.6)) ** 1.5);
  track.hiss(1.2, 2.6, 400, 2500, 0.35, (t) => Math.sin(Math.PI * clamp(t / 2.6)) ** 2);
  track.pad(1.6, 3.2, ['D3', 'A3', 'D4', 'F#4', 'A4', 'D5'], 0.03, 1.4, 1.2);
  track.bell(2.8, note('A5'), 0.05, 2);
  track.room(0.5);
  return track.wav(0.6);
}

// The roulette, 7.4 s. The wheel turns for 6 s by 55 places, slowing as 1 - (1 - t)^3 (source/roulette.brs).
// A tick each time the edge between two posters passes the pointer, then a chime when it stops.
export const SPIN = { seconds: 6, places: 55 };
export function tickTimes() {
  const times = [];
  for (let k = 0; k < SPIN.places; k++) times.push((1 - Math.cbrt(1 - (k + 0.5) / SPIN.places)) * SPIN.seconds);
  return times;
}

function roulette() {
  const track = new Track(7.4, 8);
  for (const at of tickTimes()) {
    track.hiss(at, 0.015, 1800, 7000, 0.5, (t) => Math.exp(-t * 350));
    track.tone(at, 0.06, 2093, 0.05, { fade: 60, attack: 0.001 });
  }
  track.hiss(0, 6, 60, 400, 0.25, (t) => clamp(1 - t / 6) ** 2);
  track.thump(6, 60, 0.6, 5);
  track.pad(6, 1.4, ['D4', 'F#4', 'A4', 'D5'], 0.03, 0.03, 1.2);
  track.bell(6, note('D6'), 0.1, 1.4);
  track.bell(6.12, note('A5'), 0.07, 1.3);
  track.room(0.3, [0.037, 0.061, 0.089], 0.35);
  return track.wav(0.5);
}

// A poster joins the collection: a rising shimmer and two bells.
function collect() {
  const track = new Track(2.6, 3);
  track.hiss(0, 0.5, 3000, 9000, 0.12, (t) => clamp(t / 0.5) ** 2);
  track.pad(0.35, 1.6, ['A4', 'C#5', 'E5'], 0.03, 0.05, 1.2);
  track.bell(0.4, note('E6'), 0.09, 1.6);
  track.bell(0.55, note('A6'), 0.07, 1.6);
  track.room(0.3, [0.037, 0.061, 0.089], 0.35);
  return track.wav(0.4);
}

// A milestone frame: a short brass-like fanfare over a low hit.
function milestone() {
  const track = new Track(4.2, 4);
  track.thump(0, 55, 0.6, 4);
  const steps = [['D4', 0], ['A4', 0.18], ['D5', 0.36]];
  for (const [name, at] of steps) track.pad(at, 0.5, [name], 0.05, 0.02, 0.3);
  track.pad(0.6, 2.6, ['D4', 'F#4', 'A4', 'D5', 'F#5'], 0.035, 0.04, 2);
  for (const [name, at] of [['D6', 0.6], ['F#6', 0.75], ['A6', 0.9], ['D7', 1.1]]) track.bell(at, note(name), 0.06, 2);
  track.hiss(0.55, 1.5, 4000, 10000, 0.08, (t) => Math.exp(-t * 2));
  track.room(0.4, [0.041, 0.067, 0.097], 0.45);
  return track.wav(0.6);
}

// The gallery's music: 64 s that loop without a seam. Slow chords with a few soft bells, quieter than the other sounds.
function gallery() {
  const loop = 64;
  const track = new Track(loop + 10, 9);
  const chords = [['D3', 'A3', 'C#4', 'F#4'], ['B2', 'F#3', 'A3', 'D4'], ['G2', 'D3', 'F#3', 'B3'], ['A2', 'E3', 'G3', 'C#4']];
  chords.forEach((notes, i) => track.pad(i * 16, 22, notes, 0.03, 6, 7));
  const bells = [['F#5', 3], ['A5', 9], ['D5', 20], ['C#5', 27], ['B4', 37], ['E5', 44], ['A4', 53], ['C#5', 59]];
  for (const [name, at] of bells) track.bell(at, note(name), 0.035, 4);
  track.hiss(0, loop + 10, 200, 1500, 0.04, () => 1);
  track.room(0.5, [0.041, 0.067, 0.097, 0.149], 0.6);
  // What rings on past the end goes over the start, so the loop is seamless.
  const end = loop * RATE;
  for (let i = end; i < track.samples.length; i++) track.samples[i - end] += track.samples[i];
  track.samples = track.samples.slice(0, end);
  return track.wav(0, 0.4);
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  const out = fileURLToPath(new URL('../sounds', import.meta.url));
  mkdirSync(out, { recursive: true });
  for (const [name, make] of Object.entries({ logo, modern, vintage, luxury, nova, doors })) {
    const file = make();
    writeFileSync(`${out}/show_${name}.wav`, file);
    console.log(`show_${name}.wav  ${(file.length / 1024).toFixed(0)} KB`);
  }
  writeFileSync(`${out}/roulette_spin.wav`, roulette());
  writeFileSync(`${out}/collect.wav`, collect());
  writeFileSync(`${out}/milestone.wav`, milestone());
  const music = `${out}/gallery.wav`;
  writeFileSync(music, gallery());
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', music, '-codec:a', 'libmp3lame', '-b:a', '96k', `${out}/gallery.mp3`]);
  rmSync(music);
  console.log('roulette_spin.wav, collect.wav, milestone.wav and gallery.mp3');
}

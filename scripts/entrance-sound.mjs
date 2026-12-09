// An original sound for an entrance clip that has none: night air and a neon hum, doors opening, a chord that
// grows, and a soft chime as the logo appears. Everything is calculated here; no recordings are used.
const RATE = 48000;
const CHORD = [73.42, 110, 146.83, 185, 220]; // D major, low
const CHIME = [293.66, 440, 587.33, 739.99];

const clamp = (x) => Math.min(1, Math.max(0, x));
const wave = (hz, t) => Math.sin(2 * Math.PI * hz * t);

// The same noise every time, so the same clip always gives the same file
function noise(seed) {
  let state = seed;
  return () => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
    return state / 2 ** 31 - 1;
  };
}

const lowPass = (hz) => {
  const amount = 1 - Math.exp((-2 * Math.PI * hz) / RATE);
  let held = 0;
  return (x) => (held += amount * (x - held));
};

function channel(side, total, doorsAt, logoAt) {
  const random = noise(side + 1);
  const air = lowPass(350);
  const rushHigh = lowPass(900);
  const rushLow = lowPass(150);
  const detune = side ? 1.003 : 0.997;
  const samples = new Float64Array(Math.round(total * RATE));
  for (let i = 0; i < samples.length; i++) {
    const t = i / RATE;
    const hiss = random();
    const outside = clamp(1 - t / logoAt);
    let x = air(hiss) * 0.25 * outside;
    x += (wave(120, t) + 0.4 * wave(240, t)) * 0.025 * outside;

    const rush = rushHigh(hiss) - rushLow(hiss);
    const door = t - doorsAt;
    if (door > 0) {
      x += wave(58, door) * Math.exp(-door * 9) * 0.35 * clamp(door / 0.005);
      x += rush * 0.5 * Math.sin(Math.PI * clamp(door / 1.8)) ** 2;
    }

    const logo = t - logoAt;
    const swell = logo < 0 ? (t / logoAt) ** 2.5 : Math.exp(-logo * 1.6);
    for (const hz of CHORD) {
      for (const [harmonic, level] of [[1, 1], [2, 0.35], [3, 0.12 * swell]]) {
        x += (wave(hz * harmonic, t) + wave(hz * harmonic * detune, t)) * level * swell * 0.035;
      }
    }
    if (logo > 0) {
      const start = clamp(logo / 0.012);
      x += wave(46, logo) * Math.exp(-logo * 2.5) * 0.35 * start;
      CHIME.forEach((hz, n) => { x += wave(hz * (side ? 1.001 : 1), logo) * Math.exp(-logo * (2 + n * 0.5)) * 0.06 * start; });
    }
    samples[i] = x * clamp((total - t) / 0.4);
  }
  return samples;
}

// A 16-bit stereo WAV file, as a Buffer
export function entranceSound(total, doorsAt, logoAt) {
  const sides = [0, 1].map((side) => channel(side, total, doorsAt, logoAt));
  let peak = 0;
  for (const side of sides) for (const x of side) peak = Math.max(peak, Math.abs(x));
  const count = sides[0].length;
  const file = Buffer.alloc(44 + count * 4);
  file.write('RIFF', 0);
  file.writeUInt32LE(36 + count * 4, 4);
  file.write('WAVEfmt ', 8);
  file.writeUInt32LE(16, 16);
  file.writeUInt16LE(1, 20);
  file.writeUInt16LE(2, 22);
  file.writeUInt32LE(RATE, 24);
  file.writeUInt32LE(RATE * 4, 28);
  file.writeUInt16LE(4, 32);
  file.writeUInt16LE(16, 34);
  file.write('data', 36);
  file.writeUInt32LE(count * 4, 40);
  for (let i = 0; i < count; i++) {
    for (const side of [0, 1]) file.writeInt16LE(Math.round((sides[side][i] / peak) * 0.5 * 32767), 44 + i * 4 + side * 2);
  }
  return file;
}

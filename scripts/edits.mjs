// The admin page's changes to titles, years, descriptions, genres, sections and hiding.
// They are kept in _TVApp\library.json on the SSD: { videos: { id: { file, title, year, description, genres, section, hidden } } }
// Only what was changed is stored. The TV reads the file in components/ScanTask.brs.
import { closeSync, copyFileSync, existsSync, fsyncSync, mkdirSync, openSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

export const SECTIONS = ['movies', 'tv', 'family', 'other'];
const LIMITS = { title: 150, description: 1000 };
const GENRES = { count: 10, length: 30 };

const isObject = (value) => value !== null && typeof value === 'object' && !Array.isArray(value);

// Returns null for a damaged file. A file that can't be read at all is an error: saving must not replace it.
function load(file) {
  const text = readFileSync(file, 'utf8').replace(/^﻿/, '');
  try {
    const data = JSON.parse(text);
    return isObject(data) && isObject(data.videos) ? data : null;
  } catch {
    return null;
  }
}

export function openEdits(root) {
  const folder = join(root, '_TVApp');
  const file = join(folder, 'library.json');
  const backup = join(folder, 'library.backup.json');

  // Returns { data, isDamaged }. A damaged file falls back to the copy from the save before.
  function read() {
    const data = existsSync(file) ? load(file) : { videos: {} };
    if (data) return { data, isDamaged: false };
    return { data: (existsSync(backup) && load(backup)) || { videos: {} }, isDamaged: true };
  }

  // change: from checkChange. Values of null go back to automatic.
  function save(id, path, change) {
    const { data, isDamaged } = read();
    const old = isObject(data.videos[id]) ? data.videos[id] : {};
    const entry = Object.fromEntries(Object.entries({ ...old, ...change, file: path }).filter(([, value]) => value !== null));
    if (Object.keys(entry).length > 1) data.videos[id] = entry;
    else delete data.videos[id];
    write(data, isDamaged);
  }

  // For a video that was moved or renamed on the SSD: its changes follow it to its new id.
  function move(oldId, newId, path) {
    const { data, isDamaged } = read();
    if (!isObject(data.videos[oldId])) return;
    data.videos[newId] = { ...data.videos[oldId], file: path };
    delete data.videos[oldId];
    write(data, isDamaged);
  }

  function write(data, isDamaged) {
    mkdirSync(folder, { recursive: true });
    const temporary = join(folder, 'library.tmp');
    const handle = openSync(temporary, 'w');
    try {
      writeFileSync(handle, `${JSON.stringify(data, null, 2)}\n`);
      fsyncSync(handle);
    } finally {
      closeSync(handle);
    }
    // The old file stays in place until the new one is complete.
    if (isDamaged) copyFileSync(file, join(folder, `library.damaged-${Date.now()}.json`));
    else if (existsSync(file)) copyFileSync(file, backup);
    renameSync(temporary, file);
  }

  return { read, save, move };
}

// Keeps only what the TV would use, in case the file was changed by hand.
export function usableEdit(value) {
  const edit = isObject(value) ? value : {};
  const text = (key) => (typeof edit[key] === 'string' && edit[key].trim() ? edit[key].trim() : null);
  return {
    title: text('title'),
    year: Number.isInteger(edit.year) ? edit.year : null,
    description: text('description'),
    genres: Array.isArray(edit.genres) ? edit.genres.filter((genre) => typeof genre === 'string' && genre.trim()).map((genre) => genre.trim()) : null,
    section: SECTIONS.includes(edit.section) ? edit.section : null,
    hidden: edit.hidden === true,
  };
}

// Returns { change } or { problem: text for the page }.
export function checkChange(text) {
  let given;
  try {
    given = JSON.parse(text);
  } catch {
    given = null;
  }
  if (!isObject(given) || Object.keys(given).length === 0) return { problem: 'Nothing to save.' };

  const change = {};
  for (const [key, value] of Object.entries(given)) {
    if (key === 'title' || key === 'description') {
      if (value !== null && typeof value !== 'string') return { problem: `That ${key} can't be used.` };
      const clean = (value ?? '').replace(/[\s\u0000-\u001f\u007f]+/g, ' ').trim();
      if (clean.length > LIMITS[key]) return { problem: `That ${key} is too long. The limit is ${LIMITS[key]} characters.` };
      change[key] = clean || null;
    } else if (key === 'genres') {
      if (value === null) {
        change.genres = null;
        continue;
      }
      if (!Array.isArray(value) || value.some((genre) => typeof genre !== 'string')) return { problem: "Those genres can't be used." };
      const seen = new Set();
      const genres = [];
      for (const genre of value) {
        const clean = genre.replace(/[\s\u0000-\u001f\u007f]+/g, ' ').trim();
        if (!clean || seen.has(clean.toLowerCase())) continue;
        if (clean.length > GENRES.length) return { problem: `A genre can have up to ${GENRES.length} characters.` };
        seen.add(clean.toLowerCase());
        genres.push(clean);
      }
      if (genres.length > GENRES.count) return { problem: `Up to ${GENRES.count} genres can be saved.` };
      change.genres = genres;
    } else if (key === 'year') {
      if (value !== null && !(Number.isInteger(value) && value >= 1880 && value <= 2100)) return { problem: 'The year should be a number such as 2020.' };
      change.year = value;
    } else if (key === 'section') {
      if (value !== null && !SECTIONS.includes(value)) return { problem: "That section doesn't exist." };
      change.section = value;
    } else if (key === 'hidden') {
      if (typeof value !== 'boolean') return { problem: "That can't be saved." };
      change.hidden = value || null;
    } else {
      return { problem: "That can't be changed here." };
    }
  }
  return { change };
}

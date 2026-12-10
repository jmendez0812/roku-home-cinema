// The title, year and section a video gets by itself, for the admin page.
// Follows BuildFolder in source/library.brs. tests/admin.test.mjs checks that both agree.
const TAGS = '2160p|1080p|1080i|720p|576p|480p|4k|uhd|blu-?ray|b[dr]rip|web-?rip|web-dl|web dl|hdtv|hdrip|dvd-?rip|remux|[xh][ .]?26[45]|hevc|hdr10|hdr';
const RELEASE = new RegExp(`^(.+?)[ ([-]+(?:${TAGS})(?![a-z0-9]).*$`, 'i');
const FOLDERS = {
  movies: 'movies', movie: 'movies', films: 'movies',
  'tv series': 'tv', 'tv shows': 'tv', tv: 'tv', series: 'tv', shows: 'tv',
  'family videos': 'family', 'home videos': 'family', family: 'family', photos: 'family', pictures: 'family',
};

function readable(name) {
  let text = name.replaceAll('_', ' ');
  if (!text.includes(' ')) text = text.replaceAll('.', ' ');
  return text.replace(/ +/g, ' ').trim();
}

function movieName(name, maxYear) {
  let text = readable(name);
  const cut = RELEASE.exec(text);
  if (cut) text = cut[1];
  const bracketed = /^(.+?) *[([]((?:19|20)\d\d)[)\]]/.exec(text);
  const found = bracketed ?? /^(.*[^ ]) +((?:19|20)\d\d)(?: .*)?$/.exec(text);
  const hasYear = found && Number(found[2]) <= maxYear;
  if (hasYear) text = found[1];
  return { title: text.replace(/[ ([-]+$/, '') || readable(name), year: hasYear ? Number(found[2]) : 0, isRelease: Boolean(cut || bracketed) };
}

// path: "Movies/Example (2020)/example.mkv"
// onlyVideo: no other video in that folder
// info: the contents of info.json, if any
// chosen: the section picked on the admin page, if any
export function automaticDetails(path, { onlyVideo = false, info = null, chosen = null, maxYear = new Date().getFullYear() + 1 } = {}) {
  const folders = path.split('/');
  const name = folders.pop();
  const base = name.replace(/\.[^.]*$/, '');
  const movie = movieName(base, maxYear);
  const episode = /^(.+?)[ -]+s\d{1,2} ?e\d{1,3}(?!\d)/i.exec(readable(base));

  const key = folders[0]?.toLowerCase() ?? '';
  let section = Object.hasOwn(FOLDERS, key) ? FOLDERS[key] : 'other';
  if (section === 'other') {
    // Screen recorders make MKVs too, with the date first.
    const isMovie = !/^\d{4}-\d{2}-\d{2}/.test(name) && (movie.isRelease || /\.mkv$/i.test(name));
    if (episode) section = 'tv';
    else if (isMovie) section = 'movies';
  }

  const used = chosen ?? section;
  let { title, year } = movie;
  if (used === 'tv' && episode) {
    title = episode[1];
    year = 0;
  } else if (used === 'movies') {
    if (onlyVideo && year === 0 && folders.length > 1) {
      const fromFolder = movieName(folders.at(-1), maxYear);
      if (fromFolder.year > 0) ({ title, year } = fromFolder);
    }
  } else {
    title = readable(base);
    year = 0;
  }

  const text = (value) => (typeof value === 'string' ? value.trim() : '');
  const extra = onlyVideo && info && typeof info === 'object' ? info : {};
  return {
    title: text(extra.title) || title,
    year: Number.isInteger(extra.year) ? extra.year : year,
    description: text(extra.description),
    genres: Array.isArray(extra.genres) ? extra.genres.map(text).filter(Boolean) : [],
    section,
  };
}

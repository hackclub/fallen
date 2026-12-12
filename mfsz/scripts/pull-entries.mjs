// Writes the makers' entries from Fallen (fallen.hackclub.com/faire, Api::FaireController#entries) into
// src/content/pulled/<slug>/ as project.yaml and photos, the same shape as a hand-written project in
// src/content/projects, so the site stays static: every photo is built into dist/ and nothing loads from Fallen in the
// visitor's browser. The folder is the script's own and gitignored; it's emptied each run.
//
// An entry the build couldn't take (a link it can't read, a photo that won't decode or is huge) is skipped and
// logged, so one bad entry never stops the site updating for everyone. Photos and videos are kept in .cache/media
// by checksum, so a change to one entry doesn't download everyone's files again.
//
//   node scripts/pull-entries.mjs                     # from FALLEN_URL, default https://fallen.hackclub.com
//   node scripts/pull-entries.mjs /tmp/entries.json   # from a file the Dockerfile already fetched
import { copyFileSync, existsSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import sharp from 'sharp'
import { CATEGORIES } from '../src/lib/categories.ts'

const DIR = 'src/content/pulled'
// Demo videos are served as they are, not built, so they go straight into public/.
const VIDEOS = 'public/videos'
const MEDIA = '.cache/media'
const TYPES = { jpeg: 'jpg', png: 'png', webp: 'webp', gif: 'gif' }
// The largest photo the build will resize: a phone's 48 MP, with room. Bigger ones are skipped, not decoded.
const MAX_PIXELS = 50_000_000
const MAX_PHOTO_BYTES = 10 * 1024 * 1024
const MAX_VIDEO_BYTES = 50 * 1024 * 1024
const base = process.env.FALLEN_URL ?? 'https://fallen.hackclub.com'

const source = process.argv[2]
const feed = source ? JSON.parse(readFileSync(source, 'utf8')) : await (await fetch(`${base}/api/faire/entries`)).json()
const entries = Array.isArray(feed.entries) ? feed.entries : []
// Which countries the people who qualified come from (older feeds sent counts).
const countries = Array.isArray(feed.countries) ? feed.countries : Object.keys(feed.countries ?? {})

rmSync(DIR, { recursive: true, force: true })
mkdirSync(DIR, { recursive: true })
rmSync(VIDEOS, { recursive: true, force: true })
mkdirSync(VIDEOS, { recursive: true })
mkdirSync(MEDIA, { recursive: true })

// Hand-written projects keep their URLs.
const taken = new Set(existsSync('src/content/projects') ? readdirSync('src/content/projects') : [])
const slugFor = (entry) => {
  const base =
    entry.title.en
      .toLowerCase()
      .normalize('NFKD')
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-+|-+$/g, '')
      .slice(0, 40) || String(entry.id).replace(/[^a-z0-9]+/gi, '-').toLowerCase()
  let slug = base
  for (let n = 2; taken.has(slug); n++) slug = `${base}-${n}`
  taken.add(slug)
  return slug
}

// YAML's double-quoted strings are JSON strings, so JSON.stringify quotes any text safely.
const q = (value) => JSON.stringify(value ?? '')
const text = (value) => typeof value === 'string' && value.trim().length > 0
const both = (pair) => pair && text(pair.en) && text(pair.zh)

// What the site's own schema (src/content.config.ts) would refuse, checked here so it never reaches the build.
function problem(entry) {
  if (!entry || typeof entry.id !== 'string') return 'no id'
  if (!['title', 'tagline', 'story'].every((key) => both(entry[key]))) return 'missing text'
  if (!(entry.category in CATEGORIES)) return 'unknown category'
  if (!Array.isArray(entry.makers) || !entry.makers.length) return 'no makers'
  if (!entry.makers.every((m) => text(m?.name) && /^[A-Z]{2}$/.test(m?.country ?? ''))) return 'a maker without a name or country'
  if (entry.booth != null && !/^[A-Z0-9]{1,4}$/.test(entry.booth)) return 'bad booth'
  if (entry.number != null && !(Number.isInteger(entry.number) && entry.number > 0)) return 'bad number'
  if (entry.link != null) {
    try {
      const url = new URL(entry.link)
      if (!['http:', 'https:'].includes(url.protocol) || !url.hostname.includes('.') || url.username) return 'bad link'
    } catch {
      return 'bad link'
    }
  }
  if (!Array.isArray(entry.photos) || !entry.photos.length) return 'no photos'
  if (!Array.isArray(entry.built_with) || !entry.built_with.every((p) => typeof p === 'string')) return 'bad parts'
}

// A file from Fallen, from the cache if it's been fetched before. Returns its path, or throws.
const used = new Set()
async function fetchOnce(url, checksum, limit) {
  const path = join(MEDIA, String(checksum).replace(/[^a-z0-9]/gi, '').slice(0, 40) || 'unnamed')
  used.add(path)
  if (existsSync(path)) return path
  const response = await fetch(url)
  if (!response.ok) throw new Error(`download failed (${response.status})`)
  const bytes = Buffer.from(await response.arrayBuffer())
  if (bytes.length > limit) throw new Error('too big')
  writeFileSync(path, bytes)
  return path
}

let pulled = 0
for (const entry of entries) {
  const why = problem(entry)
  if (why) {
    console.warn(`[pull] skipping ${entry?.id ?? '?'}: ${why}`)
    continue
  }
  try {
    const photos = []
    for (const photo of entry.photos) {
      const path = await fetchOnce(photo.url, photo.checksum ?? photo.url, MAX_PHOTO_BYTES)
      // Reads the header only; a photo that won't decode, or would take too much memory to resize, is refused here.
      const meta = await sharp(path, { limitInputPixels: MAX_PIXELS }).metadata()
      if (!TYPES[meta.format] || !meta.width || !meta.height || meta.width * meta.height > MAX_PIXELS)
        throw new Error(`photo ${photos.length + 1} isn't a photo the site can show`)
      await sharp(path, { limitInputPixels: MAX_PIXELS }).stats() // decodes it once, so a corrupt one fails here
      photos.push({ path, ext: TYPES[meta.format] })
    }

    let video
    if (entry.video) {
      const path = await fetchOnce(entry.video.url, entry.video.checksum, MAX_VIDEO_BYTES)
      if (readFileSync(path).subarray(4, 8).toString('latin1') !== 'ftyp') throw new Error("the video isn't an MP4")
      video = path
    }

    const slug = slugFor(entry)
    const dir = join(DIR, slug)
    mkdirSync(dir)
    const names = photos.map((photo, i) => {
      copyFileSync(photo.path, join(dir, `${i + 1}.${photo.ext}`))
      return `./${i + 1}.${photo.ext}`
    })
    // Named by its checksum, so a phone that has it cached keeps it, and a new upload gets a new name.
    let videoUrl
    if (video) {
      const name = `${slug}-${String(entry.video.checksum).replace(/[^a-z0-9]/gi, '').slice(0, 10)}.mp4`
      copyFileSync(video, join(VIDEOS, name))
      videoUrl = `/videos/${name}`
    }

    const lines = [
      `# Pulled from Fallen (${q(entry.id)}); edit it there, not here.`,
      ...(entry.number ? [`number: ${entry.number}`] : []),
      ...(entry.booth ? [`booth: ${q(entry.booth)}`] : []),
      `category: ${q(entry.category)}`,
      ...['title', 'tagline', 'story'].flatMap((key) => [`${key}:`, `  en: ${q(entry[key].en)}`, `  zh: ${q(entry[key].zh)}`]),
      `makers:`,
      ...entry.makers.map((m) => `  - { name: ${q(m.name)}, country: ${q(m.country)} }`),
      `photos: [${names.map(q).join(', ')}]`,
      `built_with: [${entry.built_with.map(q).join(', ')}]`,
      ...(entry.link ? [`link: ${q(entry.link)}`] : []),
      ...(videoUrl ? [`video: ${q(videoUrl)}`] : []),
    ]
    writeFileSync(join(dir, 'project.yaml'), lines.join('\n') + '\n')
    pulled++
  } catch (error) {
    console.warn(`[pull] skipping ${entry.id}: ${error.message}`)
  }
}

// Files no entry uses any more (hidden, deleted, replaced) leave the cache too.
for (const name of readdirSync(MEDIA)) if (!used.has(join(MEDIA, name))) rmSync(join(MEDIA, name))

// Which countries the people who qualified come from, for the map: it fills in before the entries do.
writeFileSync(join(DIR, 'countries.json'), JSON.stringify(countries.filter((c) => /^[A-Z]{2}$/.test(c))))
// And how many qualified, for the hero line.
writeFileSync(join(DIR, 'people.json'), JSON.stringify(Number.isInteger(feed.people) && feed.people > 0 ? feed.people : null))

console.log(`Pulled ${pulled} of ${entries.length} entr${entries.length === 1 ? 'y' : 'ies'} from Fallen`)

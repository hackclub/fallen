// Writes the makers' entries from Fallen (fallen.hackclub.com/faire, Api::FaireController#entries) into
// src/content/pulled/<slug>/ as project.yaml and photos, the same shape as a hand-written project in
// src/content/projects, so the site stays static: every photo is built into dist/ and nothing loads from Fallen in the
// visitor's browser. The folder is the script's own and gitignored; it's emptied each run.
//
//   node scripts/pull-entries.mjs                     # from FALLEN_URL, default https://fallen.hackclub.com
//   node scripts/pull-entries.mjs /tmp/entries.json   # from a file the Dockerfile already fetched
import { existsSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'

const DIR = 'src/content/pulled'
// Demo videos are served as they are, not built, so they go straight into public/.
const VIDEOS = 'public/videos'
const TYPES = { 'image/jpeg': 'jpg', 'image/png': 'png', 'image/webp': 'webp', 'image/gif': 'gif' }
const base = process.env.FALLEN_URL ?? 'https://fallen.hackclub.com'

const source = process.argv[2]
const { entries, countries = {} } = source
  ? JSON.parse(readFileSync(source, 'utf8'))
  : await (await fetch(`${base}/api/faire/entries`)).json()

rmSync(DIR, { recursive: true, force: true })
mkdirSync(DIR, { recursive: true })
rmSync(VIDEOS, { recursive: true, force: true })
mkdirSync(VIDEOS, { recursive: true })

// Hand-written projects keep their URLs.
const taken = new Set(existsSync('src/content/projects') ? readdirSync('src/content/projects') : [])
const slugFor = (entry) => {
  const base =
    entry.title.en
      .toLowerCase()
      .normalize('NFKD')
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-+|-+$/g, '')
      .slice(0, 40) || entry.id.replace(/[^a-z0-9]+/gi, '-').toLowerCase()
  let slug = base
  for (let n = 2; taken.has(slug); n++) slug = `${base}-${n}`
  taken.add(slug)
  return slug
}

// YAML's double-quoted strings are JSON strings, so JSON.stringify quotes any text safely.
const q = (value) => JSON.stringify(value ?? '')

for (const entry of entries) {
  const slug = slugFor(entry)
  const dir = join(DIR, slug)
  mkdirSync(dir)

  const photos = []
  for (const [i, photo] of entry.photos.entries()) {
    const response = await fetch(photo.url)
    if (!response.ok) throw new Error(`${entry.id}: photo ${i + 1} failed (${response.status})`)
    const ext = TYPES[response.headers.get('content-type')?.split(';')[0]] ?? 'jpg'
    writeFileSync(join(dir, `${i + 1}.${ext}`), Buffer.from(await response.arrayBuffer()))
    photos.push(`./${i + 1}.${ext}`)
  }

  // Named by its checksum, so a phone that has it cached keeps it, and a new upload gets a new name.
  let video
  if (entry.video) {
    const response = await fetch(entry.video.url)
    if (!response.ok) throw new Error(`${entry.id}: video failed (${response.status})`)
    const name = `${slug}-${entry.video.checksum.replace(/[^a-z0-9]/gi, '').slice(0, 10)}.mp4`
    writeFileSync(join(VIDEOS, name), Buffer.from(await response.arrayBuffer()))
    video = `/videos/${name}`
  }

  const lines = [
    `# Pulled from Fallen (${entry.id}); edit it there, not here.`,
    ...(entry.booth ? [`booth: ${q(entry.booth)}`] : []),
    `category: ${q(entry.category)}`,
    ...['title', 'tagline', 'story'].flatMap((key) => [`${key}:`, `  en: ${q(entry[key].en)}`, `  zh: ${q(entry[key].zh)}`]),
    `makers:`,
    ...entry.makers.map((m) => `  - { name: ${q(m.name)}, country: ${q(m.country)} }`),
    `photos: [${photos.map(q).join(', ')}]`,
    `built_with: [${entry.built_with.map(q).join(', ')}]`,
    ...(entry.link ? [`link: ${q(entry.link)}`] : []),
    ...(video ? [`video: ${q(video)}`] : []),
  ]
  writeFileSync(join(dir, 'project.yaml'), lines.join('\n') + '\n')
}

// How many people who qualified come from each country, for the map: it fills in before the entries do.
writeFileSync(join(DIR, 'countries.json'), JSON.stringify(countries))

console.log(`Pulled ${entries.length} entr${entries.length === 1 ? 'y' : 'ies'} from Fallen`)

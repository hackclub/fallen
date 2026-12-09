// Chinese headings use Noto Serif SC, which is 25 MB for every character. The site's text is all known at build
// time, so this cuts it down to the characters the source uses: tens of KB per weight. The integration in
// astro.config.mjs runs it before a build and again in dev whenever a source file changes; `npm run fonts` runs it
// by hand. The full font is downloaded once into .cache/.
import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import subsetFont from 'subset-font'

const SOURCE = '.cache/NotoSerifSC.ttf'
const URL = 'https://github.com/google/fonts/raw/main/ofl/notoserifsc/NotoSerifSC%5Bwght%5D.ttf'
const WEIGHTS = [600, 900]
const OUT = 'public/fonts'
const MANIFEST = 'src/lib/fonts.json'

// CJK ideographs, their punctuation and full-width forms; everything else is drawn by Lora.
const CJK = /[　-〿㐀-䶿一-鿿＀-￯‘-”…·]/gu

const files = (dir) =>
  readdirSync(dir).flatMap((name) => {
    const path = join(dir, name)
    return statSync(path).isDirectory() ? files(path) : /\.(astro|ts|yaml|md)$/.test(name) ? [path] : []
  })

let last = ''

// Returns true when the character set changed and new fonts were written.
export async function subset() {
  const chars = new Set()
  for (const file of files('src')) for (const [c] of readFileSync(file, 'utf8').matchAll(CJK)) chars.add(c)
  // Country names are made from each maker's country code at build time, so they're not in the source as text.
  // So are the countries on the map, from everyone who qualified (src/content/pulled/countries.json).
  const regions = new Intl.DisplayNames(['zh-Hans'], { type: 'region' })
  const shorter = JSON.parse(readFileSync('src/lib/country-names.json', 'utf8'))
  const codes = new Set()
  for (const file of files('src/content'))
    for (const [, code] of readFileSync(file, 'utf8').matchAll(/country:\s*['"]?([A-Za-z]{2})\b/g)) codes.add(code.toUpperCase())
  const pulled = 'src/content/pulled/countries.json'
  if (existsSync(pulled)) {
    const saved = JSON.parse(readFileSync(pulled, 'utf8'))
    for (const code of Array.isArray(saved) ? saved : Object.keys(saved)) codes.add(code)
  }
  for (const code of codes)
    for (const [c] of (shorter[code]?.zh ?? regions.of(code) ?? '').matchAll(CJK)) chars.add(c)
  const text = [...chars].sort().join('')
  if (text === last && existsSync(MANIFEST)) return false
  last = text

  if (!existsSync(SOURCE)) {
    mkdirSync('.cache', { recursive: true })
    console.log('Downloading Noto Serif SC…')
    const response = await fetch(URL)
    if (!response.ok) throw new Error(`Noto Serif SC: ${response.status}`)
    writeFileSync(SOURCE, Buffer.from(await response.arrayBuffer()))
  }

  const full = readFileSync(SOURCE)
  const manifest = {}
  const fonts = []
  for (const weight of WEIGHTS) {
    const font = await subsetFont(full, text, { targetFormat: 'woff2', variationAxes: { wght: weight } })
    const name = `noto-serif-sc-${weight}-${createHash('sha1').update(font).digest('hex').slice(0, 8)}.woff2`
    fonts.push([name, font])
    manifest[weight] = `/fonts/${name}`
  }
  const previous = existsSync(MANIFEST) ? readFileSync(MANIFEST, 'utf8') : ''
  const next = JSON.stringify(manifest, null, 2) + '\n'
  // The manifest is committed but the fonts aren't, so a fresh checkout has the one without the other: write them.
  if (previous === next && fonts.every(([name]) => existsSync(join(OUT, name)))) return false

  mkdirSync(OUT, { recursive: true })
  for (const old of readdirSync(OUT)) if (old.startsWith('noto-serif-sc-')) rmSync(join(OUT, old))
  for (const [name, font] of fonts) writeFileSync(join(OUT, name), font)
  writeFileSync(MANIFEST, next)
  console.log(`Noto Serif SC: ${chars.size} characters, ${fonts.map(([, f]) => `${(f.length / 1024).toFixed(0)} KB`).join(' + ')}`)
  return true
}

if (import.meta.url === `file://${process.argv[1]}`) await subset()

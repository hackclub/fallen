import { getCollection, type CollectionEntry } from 'astro:content'
import { existsSync, readFileSync } from 'node:fs'
import { country } from './countries'

export type Project = CollectionEntry<'projects'>

// Every project, by booth and then name; ones without a booth yet go last.
export async function projects() {
  const all = await getCollection('projects')
  return all.sort(
    (a, b) =>
      (a.data.booth ?? '~').localeCompare(b.data.booth ?? '~', 'en', { numeric: true }) ||
      a.data.title.en.localeCompare(b.data.title.en),
  )
}

// Where they came from, most people first: everyone who qualified for the trip (Fallen counts them by country,
// scripts/pull-entries.mjs saves it), and the makers on the projects here, whichever is more for each country.
export function countries(list: Project[]) {
  const counts = new Map<string, number>(Object.entries(qualified()))
  const makers = new Map<string, number>()
  for (const p of list) for (const m of p.data.makers) makers.set(m.country, (makers.get(m.country) ?? 0) + 1)
  for (const [code, n] of makers) counts.set(code, Math.max(n, counts.get(code) ?? 0))
  return [...counts].sort((a, b) => b[1] - a[1]).map(([code, makers]) => ({ ...country(code), makers }))
}

function qualified(): Record<string, number> {
  const file = 'src/content/pulled/countries.json'
  return existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : {}
}

export const makerCount = (list: Project[]) => list.reduce((n, p) => n + p.data.makers.length, 0)

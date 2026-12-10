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

// Where they came from: every country someone who qualified for the trip lives in (Fallen says which, not how many;
// scripts/pull-entries.mjs saves it), and the makers' on the projects here. Most makers first, then by name.
export function countries(list: Project[]) {
  const counts = new Map<string, number>(qualified().map((code) => [code, 0]))
  for (const p of list) for (const m of p.data.makers) counts.set(m.country, (counts.get(m.country) ?? 0) + 1)
  return [...counts]
    .map(([code, makers]) => ({ ...country(code), makers }))
    .sort((a, b) => b.makers - a.makers || a.en.localeCompare(b.en))
}

function qualified(): string[] {
  const file = 'src/content/pulled/countries.json'
  const saved = existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : []
  return Array.isArray(saved) ? saved : Object.keys(saved)
}

export const makerCount = (list: Project[]) => list.reduce((n, p) => n + p.data.makers.length, 0)

// Everyone who qualified for the trip (scripts/pull-entries.mjs saves it), or the makers here if that's more or unknown.
export function teenCount(list: Project[]) {
  const file = 'src/content/pulled/people.json'
  const saved = existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : null
  return Math.max(typeof saved === 'number' ? saved : 0, makerCount(list))
}

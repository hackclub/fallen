import { getCollection, type CollectionEntry } from 'astro:content'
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

// The countries makers came from, most makers first.
export function countries(list: Project[]) {
  const counts = new Map<string, number>()
  for (const p of list) for (const m of p.data.makers) counts.set(m.country, (counts.get(m.country) ?? 0) + 1)
  return [...counts].sort((a, b) => b[1] - a[1]).map(([code, makers]) => ({ ...country(code), makers }))
}

export const makerCount = (list: Project[]) => list.reduce((n, p) => n + p.data.makers.length, 0)

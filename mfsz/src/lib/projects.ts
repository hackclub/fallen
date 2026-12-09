import { getCollection, type CollectionEntry } from 'astro:content'
import { country } from './countries'

export type Project = CollectionEntry<'projects'>

// Every project, by booth and then name. A production build with placeholder projects in it fails, so the sample content
// used to design the page can't go live by accident; ALLOW_SAMPLES=1 builds it anyway, for a preview deploy.
export async function projects() {
  const all = await getCollection('projects')
  const samples = all.filter((p) => p.data.sample)
  if (import.meta.env.PROD && samples.length && process.env.ALLOW_SAMPLES !== '1')
    throw new Error(
      `${samples.length} sample project(s) still in src/content/projects (${samples.map((p) => p.id).join(', ')}). ` +
        'Replace them with real ones, or set ALLOW_SAMPLES=1 for a preview build.',
    )
  return all.sort(
    (a, b) =>
      a.data.booth.localeCompare(b.data.booth, 'en', { numeric: true }) || a.data.title.en.localeCompare(b.data.title.en),
  )
}

// The countries makers came from, most makers first.
export function countries(list: Project[]) {
  const counts = new Map<string, number>()
  for (const p of list) for (const m of p.data.makers) counts.set(m.country, (counts.get(m.country) ?? 0) + 1)
  return [...counts].sort((a, b) => b[1] - a[1]).map(([code, makers]) => ({ ...country(code), makers }))
}

export const makerCount = (list: Project[]) => list.reduce((n, p) => n + p.data.makers.length, 0)

// What the gallery's search box looks through: both titles, makers, countries in both languages and the parts.
export function searchText(p: Project) {
  const d = p.data
  return [
    d.title.en,
    d.title.zh,
    ...d.makers.flatMap((m) => {
      const c = country(m.country)
      return [m.name, c.en, c.zh]
    }),
    ...d.built_with,
  ]
    .join(' ')
    .toLowerCase()
}

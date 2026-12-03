import { router } from '@inertiajs/svelte'

// A response leaves its deferred props out and asks for them in a second request, so every visit, including the one
// an action redirects back to, starts with them undefined: each Deferred block falls back to its skeleton and sweeps
// in again, and every number rolls in from nothing. For a view shown before (the same component and URL, query and
// all), this fills them with what that view last had, just before Inertia applies the response. Inertia still asks
// for the fresh ones and they replace these in place. Another tab or page of a list is a different URL, so its
// rows, which can have another shape entirely, never stand in for these. Kept in memory for the tab's life.
const LIMIT = 40
const seen = new Map<string, Record<string, unknown>>()

export function keepDeferredProps(applies: (component: string) => boolean) {
  router.on('beforeUpdate', (event) => {
    const page = event.detail.page
    if (!applies(page.component)) return

    const view = `${page.component} ${page.url}`
    const last = seen.get(view)
    if (last) {
      for (const props of Object.values(page.deferredProps ?? {})) {
        for (const prop of props) {
          if (page.props[prop] === undefined && last[prop] !== undefined) page.props[prop] = last[prop]
        }
      }
    }

    seen.delete(view)
    seen.set(view, page.props)
    if (seen.size > LIMIT) seen.delete(seen.keys().next().value!)
  })
}

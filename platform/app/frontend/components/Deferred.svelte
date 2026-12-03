<script lang="ts">
  import { page } from '@inertiajs/svelte'
  import Reveal from '@/components/Reveal.svelte'
  import { deferredProps } from '@/lib/deferredProps'
  import type { Snippet } from 'svelte'

  // Inertia's <Deferred>, with its content revealed over the fallback by skullet's sweep (Reveal). Same props, for
  // the plain keys this app defers; a prop the server rescued keeps showing the fallback.
  let { data, fallback, children }: { data: string | string[]; fallback: Snippet; children: Snippet } =
    $props()

  const keys = $derived(Array.isArray(data) ? data : [data])
  // What skullet remembers the content's shape under (Reveal). The query is in it, since a tab or a filter has a shape
  // of its own, but not the path, so one person's page lends its shape to the next person's.
  const shape = $derived(`${page.component}${page.url.replace(/^[^?]*/, '')} ${keys.join(',')}`)
  // So a list inside can ask for its next page by these props alone (DataTable)
  deferredProps.set(() => keys)
  const loaded = $derived(
    keys.every((key) => page.props[key] !== undefined && !(page.rescuedProps ?? []).includes(key)),
  )
</script>

<Reveal loading={!loaded} skeleton={fallback} id={shape}>{@render children()}</Reveal>

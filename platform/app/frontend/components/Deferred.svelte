<script lang="ts">
  import { page } from '@inertiajs/svelte'
  import Reveal from '@/components/Reveal.svelte'
  import type { Snippet } from 'svelte'

  // Inertia's <Deferred>, with its content revealed over the fallback by skullet's sweep (Reveal). Same props, for
  // the plain keys this app defers; a prop the server rescued keeps showing the fallback. `ready` overrides that for
  // a page showing what it had on the last visit (lib/lastKnown.ts) while this visit's props load.
  let {
    data,
    ready,
    fallback,
    children,
  }: { data: string | string[]; ready?: boolean; fallback: Snippet; children: Snippet } = $props()

  const keys = $derived(Array.isArray(data) ? data : [data])
  // What skullet remembers the content's shape under (Reveal). The query is in it, since a tab or a filter has a shape
  // of its own, but not the path, so one person's page lends its shape to the next person's.
  const shape = $derived(`${page.component}${page.url.replace(/^[^?]*/, '')} ${keys.join(',')}`)
  const loaded = $derived(
    ready ?? keys.every((key) => page.props[key] !== undefined && !(page.rescuedProps ?? []).includes(key)),
  )
</script>

<Reveal loading={!loaded} skeleton={fallback} id={shape}>{@render children()}</Reveal>

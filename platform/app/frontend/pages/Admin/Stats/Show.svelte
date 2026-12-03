<script lang="ts" module>
  export { default as layout } from '@/layouts/AdminLayout.svelte'
</script>

<script lang="ts">
  import { page } from '@inertiajs/svelte'
  import type { ComponentProps } from 'svelte'
  import { lastKnown } from '@/lib/lastKnown'
  import ProgramStats from '@/components/admin/ProgramStats.svelte'
  import { adminStats } from '@/routes'

  let props: Omit<ComponentProps<typeof ProgramStats>, 'url' | 'datesUrl'> = $props()

  // What this same range showed last time until this visit's arrives, so the tiles and charts don't blank again
  const kept = $derived({
    active: lastKnown(`Admin/Stats active ${page.url}`, props.active),
    daily: lastKnown(`Admin/Stats daily ${page.url}`, props.daily),
    writing: lastKnown(`Admin/Stats writing ${page.url}`, props.writing),
    funnel: lastKnown(`Admin/Stats funnel ${page.url}`, props.funnel),
    sources: lastKnown(`Admin/Stats sources ${page.url}`, props.sources),
  })
</script>

<svelte:head><title>Stats · Fallen Admin</title></svelte:head>

<ProgramStats
  {...props}
  {...kept}
  url={(range) => adminStats.show({ query: range === '30d' ? {} : { range } }).url}
  datesUrl={(from, to) => adminStats.show({ query: { from, to } }).url}
/>

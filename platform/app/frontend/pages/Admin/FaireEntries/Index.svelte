<script lang="ts" module>
  export { default as layout } from '@/layouts/AdminLayout.svelte'
</script>

<script lang="ts">
  import { router } from '@inertiajs/svelte'
  import { Button } from '@/components/admin/ui/button'
  import { Input } from '@/components/admin/ui/input'
  import * as Card from '@/components/admin/ui/card'
  import Link from '@/components/Link.svelte'
  import { formatDateTime } from '@/lib/format'
  import { adminFaireEntries, adminFaireEntry, adminUser, faireEntries } from '@/routes'
  import type { AdminFaireEntry, Pagy } from '@/types'

  // Every Maker Faire entry (Admin::FaireEntriesController). Booths are set here; hiding takes one off
  // mfsz.hackclub.com, and "Show anyway" puts one on before it's finished. Edit opens the maker's own editor. The
  // site picks changes up within a few minutes.
  let { site_url, entries, pagy }: { site_url: string; entries?: AdminFaireEntry[]; pagy?: Pagy } = $props()

  const status = (entry: AdminFaireEntry) =>
    entry.hidden
      ? 'Hidden'
      : entry.complete
        ? 'On the site'
        : entry.published
          ? 'On the site, not finished'
          : entry.forced
            ? 'Shown anyway once it has a photo, its text and every country'
            : 'Not finished'

  const change = (entry: AdminFaireEntry, fields: { booth?: string; hidden?: boolean; forced?: boolean }) =>
    router.patch(adminFaireEntry(entry.id).url, { entry: fields }, { preserveScroll: true })
</script>

<svelte:head><title>Maker Faire · Fallen Admin</title></svelte:head>

<div class="mb-5">
  <h1 class="text-2xl font-semibold tracking-tight">Maker Faire entries</h1>
  <p class="text-sm text-muted-foreground">
    What qualified makers wrote for <a href={site_url} class="underline">{site_url.replace('https://', '')}</a
    >. A complete entry is on the site unless it's hidden. One that isn't finished can be shown anyway once it
    has a photo, its text in one language and every maker's country. Changes show on the site within a few
    minutes.
  </p>
</div>

<div class="grid gap-3">
  {#each entries ?? [] as entry (entry.id)}
    <Card.Root>
      <Card.Content class="flex flex-wrap items-center gap-4">
        <div class="min-w-0 flex-1">
          <p class="font-medium">
            {entry.title_en || entry.title_zh || 'Untitled'}
            <span class="text-muted-foreground">{entry.title_zh}</span>
          </p>
          <p class="text-sm text-muted-foreground">
            <Link href={adminUser(entry.user_id).url} class="underline">{entry.maker}</Link> · updated {formatDateTime(
              entry.updated_at,
            )}
            · {status(entry)}
          </p>
        </div>
        <label class="flex items-center gap-2 text-sm">
          Booth
          <Input
            class="w-20"
            maxlength={4}
            value={entry.booth ?? ''}
            onchange={(e) => change(entry, { booth: e.currentTarget.value })}
          />
        </label>
        {#if !entry.complete}
          <Button size="sm" variant="outline" onclick={() => change(entry, { forced: !entry.forced })}>
            {entry.forced ? "Don't show until finished" : 'Show anyway'}
          </Button>
        {/if}
        <Button size="sm" variant="outline" href={faireEntries.show(entry.id).url}>Edit</Button>
        <Button size="sm" variant="outline" onclick={() => change(entry, { hidden: !entry.hidden })}>
          {entry.hidden ? 'Show' : 'Hide'}
        </Button>
      </Card.Content>
    </Card.Root>
  {:else}
    <p class="text-sm text-muted-foreground">No entries yet.</p>
  {/each}
</div>

{#if pagy && pagy.pages > 1}
  <div class="mt-4 flex gap-2">
    {#if pagy.prev}<Button
        size="sm"
        variant="outline"
        href={adminFaireEntries.index({ query: { page: pagy.prev } }).url}>Previous</Button
      >{/if}
    {#if pagy.next}<Button
        size="sm"
        variant="outline"
        href={adminFaireEntries.index({ query: { page: pagy.next } }).url}>Next</Button
      >{/if}
  </div>
{/if}

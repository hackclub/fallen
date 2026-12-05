<script lang="ts" module>
  export { default as layout } from '@/layouts/AdminLayout.svelte'
</script>

<script lang="ts">
  import { cn } from '@/lib/utils'
  import Link from '@/components/Link.svelte'
  import { lastKnown } from '@/lib/lastKnown'
  import type { ColumnDef } from '@tanstack/table-core'
  import Play from '@lucide/svelte/icons/play'
  import DataTable from '@/components/admin/DataTable.svelte'
  import DataTableSkeleton from '@/components/admin/DataTableSkeleton.svelte'
  import LinkTabs from '@/components/admin/LinkTabs.svelte'
  import TabCount from '@/components/admin/TabCount.svelte'
  import ListToolbar from '@/components/admin/ListToolbar.svelte'
  import { buttonVariants } from '@/components/admin/ui/button'
  import { renderComponent } from '@/components/admin/ui/data-table'
  import Deferred from '@/components/Deferred.svelte'
  import PersonChip from '@/components/review/PersonChip.svelte'
  import QueueProjectCell from '@/components/review/QueueProjectCell.svelte'
  import StatusBadge from '@/components/review/StatusBadge.svelte'
  import { timeAgo } from '@/lib/format'
  import { money } from '@/lib/submission'
  import { adminSignOffs, reviewNext, reviewSubmissions } from '@/routes'
  import { shared } from '@/lib/shared.svelte'
  import type { Pagy, ReviewQueueRow } from '@/types'

  let {
    submissions,
    pagy,
    counts: freshCounts,
    tab,
    query,
    matches,
  }: {
    submissions?: ReviewQueueRow[]
    pagy?: Pagy
    counts?: {
      queue: number
      sign_off: number
      flagged: number
      mine: number
      decided: number
      oldest: string | null
    }
    tab: string
    query: string
    matches?: Record<string, number> | null
  } = $props()

  // What it was on the last visit until this visit's arrives, so the counts don't blank out on a tab switch
  const counts = $derived(lastKnown('Review/Submissions counts', freshCounts))

  // Switching tabs keeps the search.
  const tabs = $derived(
    [
      { value: 'queue', label: 'Queue' },
      { value: 'sign_off', label: 'Awaiting sign-off' },
      { value: 'mine', label: 'My reviews' },
      { value: 'decided', label: 'All decided' },
      { value: 'flagged', label: 'Flagged' },
    ].map((t) => ({
      ...t,
      href: reviewSubmissions.reviewRoot({
        query: { ...(t.value === 'queue' ? {} : { tab: t.value }), ...(query ? { query } : {}) },
      }).url,
    })),
  )

  // Matches for the search on the tabs you're not on, in tab order.
  const elsewhere = $derived(
    matches ? tabs.filter((t) => matches[t.value]).map((t) => ({ ...t, count: matches[t.value] })) : [],
  )

  const columns: ColumnDef<ReviewQueueRow>[] = $derived([
    {
      id: 'project',
      header: 'Project',
      cell: ({ row }) => renderComponent(QueueProjectCell, { row: row.original }),
    },
    {
      id: 'submitter',
      header: 'Submitted by',
      cell: ({ row }) => renderComponent(PersonChip, { person: row.original.submitter }),
    },
    {
      id: 'asked',
      header: 'Asked for',
      cell: ({ row }) =>
        `${row.original.kind === 'build' ? 'Build' : 'Design'}, ${row.original.requested_cents > 0 ? money(row.original.requested_cents) : 'no funding'}`,
    },
    tab === 'queue' || tab === 'flagged' || tab === 'sign_off'
      ? {
          id: 'waiting',
          header: 'Waiting',
          cell: ({ row }) =>
            timeAgo(tab === 'sign_off' ? row.original.proposed_at! : row.original.created_at),
        }
      : {
          id: 'funded',
          header: 'Funded',
          cell: ({ row }) => (row.original.approved_cents == null ? '—' : money(row.original.approved_cents)),
        },
    tab === 'queue'
      ? {
          id: 'claimed',
          header: 'Being reviewed by',
          // Someone working on it now, else the reviewer it was sent back to: it's still theirs.
          cell: ({ row }) =>
            row.original.claimed_by &&
            row.original.claim_expires_at &&
            new Date(row.original.claim_expires_at) > new Date()
              ? renderComponent(PersonChip, { person: row.original.claimed_by })
              : row.original.sent_back_to
                ? renderComponent(PersonChip, { person: row.original.sent_back_to })
                : '',
        }
      : tab === 'sign_off'
        ? {
            id: 'proposed_by',
            header: 'Proposed by',
            cell: ({ row }) =>
              row.original.proposed_by
                ? renderComponent(PersonChip, { person: row.original.proposed_by })
                : '',
          }
        : {
            id: 'reviewer',
            header: 'Reviewer',
            cell: ({ row }) =>
              row.original.reviewer ? renderComponent(PersonChip, { person: row.original.reviewer }) : '',
          },
    {
      id: 'status',
      header: tab === 'queue' || tab === 'sign_off' ? '' : 'Decision',
      cell: ({ row }) =>
        tab === 'queue' || tab === 'sign_off'
          ? ''
          : renderComponent(StatusBadge, { status: row.original.status }),
    },
  ])
</script>

<svelte:head><title>Design review · Fallen Admin</title></svelte:head>

<div>
  <!-- The counts come in late, so the line under the heading spans the page on a phone and keeps its height -->
  <div class="mb-6 grid grid-cols-[1fr_auto] items-end gap-x-4">
    <h1 class="min-w-0 text-2xl font-semibold tracking-tight">Design review</h1>
    <p class="col-span-2 row-start-2 min-h-lh text-sm text-muted-foreground sm:col-span-1">
      {#if counts}
        {counts.queue} waiting{#if counts.oldest}, the oldest for {timeAgo(counts.oldest).replace(
            ' ago',
            '',
          )}{/if}.
      {:else}
        &nbsp;
      {/if}
    </p>
    {#if tab === 'sign_off' && shared().auth.user?.is_admin}
      <Link
        href={adminSignOffs.index().url}
        class={cn(buttonVariants({ size: 'lg' }), 'col-start-2 row-start-1 px-4 sm:row-span-2')}
      >
        <Play data-icon="inline-start" /> Sign off
      </Link>
    {:else}
      <Link
        href={reviewNext().url}
        class={cn(buttonVariants({ size: 'lg' }), 'col-start-2 row-start-1 px-4 sm:row-span-2')}
      >
        <Play data-icon="inline-start" /> Start reviewing
      </Link>
    {/if}
  </div>

  <LinkTabs {tabs} active={tab} class="mb-4">
    {#snippet badge(value)}
      {#if value !== 'decided'}
        <TabCount
          id="Review/Submissions {value}"
          count={counts?.[value as 'queue' | 'sign_off' | 'flagged' | 'mine']}
          morph
          class={value === 'queue'
            ? 'bg-primary text-primary-foreground'
            : value === 'flagged'
              ? 'bg-red-500 text-white'
              : value === 'sign_off'
                ? 'bg-sky-100 text-sky-800 dark:bg-sky-950 dark:text-sky-300'
                : undefined}
        />
      {/if}
    {/snippet}
  </LinkTabs>

  {#key tab}
    <ListToolbar
      url={reviewSubmissions.reviewRoot({ query: tab === 'queue' ? {} : { tab } }).url}
      {query}
      reload={['submissions', 'matches']}
      placeholder="Search project, maker name or email, GitHub repo or Fallen link"
    />
  {/key}

  {#if query && elsewhere.length}
    <p class="-mt-2 mb-3 text-sm text-muted-foreground">
      {#if submissions?.length}Also{/if}
      {#each elsewhere as t, i (t.value)}{#if i > 0}{', '}{/if}<Link
          href={t.href}
          class="font-medium text-foreground underline underline-offset-2"
          >{t.count}{i === 0 ? (t.count === 1 ? ' match' : ' matches') : ''} in {t.label}</Link
        >{/each}.
    </p>
  {/if}

  <Deferred data={['submissions', 'pagy']}>
    {#snippet fallback()}
      <DataTableSkeleton
        headers={['Project', 'Submitted by', 'Asked for', 'Waiting', 'Reviewer', 'Decision']}
      />
    {/snippet}
    <DataTable {columns} data={submissions ?? []} {pagy} noun="submissions" />
  </Deferred>

  <p class="mt-6 text-xs text-muted-foreground">
    Reviews go oldest first. <Link href={reviewNext().url} class="underline">Start reviewing</Link> claims the next
    one for you for 15 minutes while the page is open; skipping lets it go.
  </p>
</div>

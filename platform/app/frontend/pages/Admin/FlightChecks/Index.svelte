<script lang="ts" module>
  export { default as layout } from '@/layouts/AdminLayout.svelte'
</script>

<script lang="ts">
  import type { ColumnDef } from '@tanstack/table-core'
  import DataTable from '@/components/admin/DataTable.svelte'
  import DataTableSkeleton from '@/components/admin/DataTableSkeleton.svelte'
  import LinkTabs from '@/components/admin/LinkTabs.svelte'
  import * as Card from '@/components/admin/ui/card'
  import { renderComponent } from '@/components/admin/ui/data-table'
  import Deferred from '@/components/Deferred.svelte'
  import PersonChip from '@/components/review/PersonChip.svelte'
  import { formatDateTime } from '@/lib/format'
  import { adminFlightChecks, adminUser } from '@/routes'
  import type { AdminFlightCheckAnswer, Pagy } from '@/types'

  // Every answer to the flight check over the dashboard (FlightCheck), newest first, with where the person stood when
  // they gave it.
  let {
    answer,
    counts,
    answers,
    pagy,
  }: {
    answer: string | null
    counts?: Record<string, number>
    answers?: AdminFlightCheckAnswer[]
    pagy?: Pagy
  } = $props()

  const ANSWERS: { value: AdminFlightCheckAnswer['answer']; label: string }[] = [
    { value: 'booked', label: 'Travel booked' },
    { value: 'yes', label: 'Coming' },
    { value: 'maybe', label: 'Maybe' },
    { value: 'no', label: 'Not coming' },
  ]
  const DESIGNS: Record<AdminFlightCheckAnswer['design'], string> = {
    approved: 'Approved',
    waiting: 'Waiting for review',
    bumped: 'Waiting, bumped',
    returned: 'Sent back',
    rejected: 'Rejected',
    none: 'Not submitted',
  }
  const label = (value: string) => ANSWERS.find((a) => a.value === value)?.label ?? value
  const total = $derived(counts ? Object.values(counts).reduce((sum, n) => sum + n, 0) : null)

  const tabs = $derived([
    { value: 'all', label: 'All', href: adminFlightChecks.index().url },
    ...ANSWERS.map((a) => ({
      ...a,
      href: adminFlightChecks.index({ query: { answer: a.value } }).url,
    })),
  ])

  const columns: ColumnDef<AdminFlightCheckAnswer>[] = [
    {
      id: 'person',
      header: 'Person',
      cell: ({ row }) =>
        renderComponent(PersonChip, { person: row.original.person, href: adminUser(row.original.person.id) }),
    },
    { id: 'answer', header: 'Answer', cell: ({ row }) => label(row.original.answer) },
    { id: 'xp', header: 'XP then', cell: ({ row }) => String(row.original.xp) },
    { id: 'design', header: 'Design then', cell: ({ row }) => DESIGNS[row.original.design] },
    { id: 'bumped', header: 'Bumped', cell: ({ row }) => (row.original.bumped ? 'Yes' : '') },
    { id: 'when', header: 'Answered', cell: ({ row }) => formatDateTime(row.original.created_at) },
  ]
</script>

<svelte:head><title>Flight checks · Fallen Admin</title></svelte:head>

<div class="mb-5">
  <h1 class="text-2xl font-semibold tracking-tight">Flight checks</h1>
  <p class="text-sm text-muted-foreground">
    Answers to the popup on the dashboard asking people with 650+ XP whether their travel to China is booked.
  </p>
</div>

<div class="mb-6 grid gap-4 sm:grid-cols-2 md:grid-cols-5">
  <Card.Root>
    <Card.Header>
      <Card.Description>Total</Card.Description>
      <Card.Title class="font-mono text-2xl">{total ?? '...'}</Card.Title>
    </Card.Header>
  </Card.Root>
  {#each ANSWERS as a (a.value)}
    <Card.Root>
      <Card.Header>
        <Card.Description>{a.label}</Card.Description>
        <Card.Title class="font-mono text-2xl">{counts ? (counts[a.value] ?? 0) : '...'}</Card.Title>
      </Card.Header>
    </Card.Root>
  {/each}
</div>

<LinkTabs {tabs} active={answer ?? 'all'} class="mb-4" />

<Deferred data={['answers', 'pagy']}>
  {#snippet fallback()}
    <DataTableSkeleton headers={['Person', 'Answer', 'XP then', 'Design then', 'Bumped', 'Answered']} />
  {/snippet}
  <DataTable {columns} data={answers ?? []} {pagy} noun="answers" />
</Deferred>

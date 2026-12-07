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
  import { formatCount } from '@/lib/format'
  import { adminTicketClaims, adminTickets, adminUser } from '@/routes'
  import type { AdminTicketStanding, Pagy } from '@/types'

  // Who qualifies for a ticket (TicketStandings): approved XP against each person's own line, which starts at
  // `start_xp` and comes down for honest review cuts to `floor_xp`, with an approved design.
  let {
    tab,
    start_xp,
    floor_xp,
    finish_xp,
    close_xp,
    deadline,
    summary,
    rows,
    pagy,
  }: {
    tab: string
    start_xp: number
    floor_xp: number
    finish_xp: number
    close_xp: number
    deadline: string
    summary?: Record<string, number>
    rows?: AdminTicketStanding[]
    pagy?: Pagy
  } = $props()

  const deadlineDay = $derived(
    new Intl.DateTimeFormat(undefined, {
      month: 'short',
      day: 'numeric',
      timeZone: 'America/New_York',
    }).format(new Date(deadline)),
  )
  const count = (key: string) => (summary ? formatCount(summary[key] ?? 0) : '...')

  const TABS = [
    { value: 'qualified', label: 'Qualified' },
    { value: 'waiting', label: 'Waiting on review' },
    { value: 'not_submitted', label: "Haven't submitted" },
    { value: 'close', label: 'Close' },
    { value: 'claimed', label: 'Claimed' },
    { value: 'owing', label: 'Still owing' },
  ]
  const tabs = $derived(
    TABS.map((t) => ({
      ...t,
      label:
        `${t.value === 'close' ? `Within ${close_xp} XP` : t.label} ${summary ? (summary[t.value === 'claimed' ? 'claims' : t.value] ?? '') : ''}`.trim(),
      href: adminTickets.show({ query: { tab: t.value } }).url,
    })),
  )

  const FLIGHT: Record<string, string> = { booked: 'Booked', yes: 'Coming', maybe: 'Maybe', no: 'Not coming' }
  const CLAIM: Record<string, string> = { pending: 'Waiting', approved: 'Approved', rejected: 'Rejected' }

  function promised(row: AdminTicketStanding) {
    const parts = [row.claim_owed_xp ? `${row.claim_owed_xp} XP` : '', row.claim_build ? 'a build' : '']
    return parts.filter(Boolean).join(' + ')
  }

  const columns: ColumnDef<AdminTicketStanding>[] = [
    {
      id: 'person',
      header: 'Person',
      cell: ({ row }) =>
        renderComponent(PersonChip, { person: row.original.person, href: adminUser(row.original.person.id) }),
    },
    {
      id: 'approved',
      header: 'Approved / line',
      cell: ({ row }) =>
        `${formatCount(row.original.approved_xp)} / ${formatCount(row.original.ticket_line)}`,
    },
    {
      id: 'waiting',
      header: 'Not yet approved',
      cell: ({ row }) => (row.original.waiting_xp ? formatCount(row.original.waiting_xp) : ''),
    },
    {
      id: 'lowered',
      header: 'Line lowered',
      cell: ({ row }) =>
        row.original.grant_memo
          ? `Granted: ${row.original.grant_memo}`
          : row.original.ticket_line < start_xp
            ? `−${formatCount(start_xp - row.original.ticket_line)}`
            : '',
    },
    {
      id: 'submission',
      header: 'Submission waiting',
      cell: ({ row }) => (row.original.pending_submission ? 'Yes' : ''),
    },
    {
      id: 'flight',
      header: 'Flight check',
      cell: ({ row }) => (row.original.flight_answer ? FLIGHT[row.original.flight_answer] : ''),
    },
    {
      id: 'claim',
      header: 'Claim',
      cell: ({ row }) =>
        row.original.claim_status
          ? [CLAIM[row.original.claim_status], promised(row.original)].filter(Boolean).join(', promised ')
          : '',
    },
  ]
</script>

<svelte:head><title>Tickets · Fallen Admin</title></svelte:head>

<div class="mb-5">
  <h1 class="text-2xl font-semibold tracking-tight">Tickets</h1>
  <p class="text-sm text-muted-foreground">
    XP, approved or not, against each person's line ({start_xp}, down to {floor_xp} for honest review cuts) with
    an approved project, by {deadlineDay}. {finish_xp} approved XP and a build come after.
    <a class="underline underline-offset-4" href={adminTicketClaims.index().url}>Approve claims</a>
  </p>
</div>

<div class="mb-6 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
  <Card.Root>
    <Card.Header>
      <Card.Description>Qualified</Card.Description>
      <Card.Title class="font-mono text-2xl">{count('qualified')}</Card.Title>
      <p class="text-xs text-muted-foreground">
        {count('unclaimed')} not claimed yet · {count('lowered')} on a lowered line
      </p>
    </Card.Header>
  </Card.Root>
  <Card.Root>
    <Card.Header>
      <Card.Description>Qualify once reviewed</Card.Description>
      <Card.Title class="font-mono text-2xl">{count('waiting')}</Card.Title>
      <p class="text-xs text-muted-foreground">Enough XP, a submission waiting for review</p>
    </Card.Header>
  </Card.Root>
  <Card.Root>
    <Card.Header>
      <Card.Description>Haven't submitted</Card.Description>
      <Card.Title class="font-mono text-2xl">{count('not_submitted')}</Card.Title>
      <p class="text-xs text-muted-foreground">Enough XP, nothing waiting to approve it</p>
    </Card.Header>
  </Card.Root>
  <Card.Root>
    <Card.Header>
      <Card.Description>Claims approved</Card.Description>
      <Card.Title class="font-mono text-2xl">{count('claims_approved')}</Card.Title>
      <p class="text-xs text-muted-foreground">
        {count('claims_pending')} waiting · {count('owing')} still owe XP or a build
      </p>
    </Card.Header>
  </Card.Root>
</div>

<LinkTabs {tabs} active={tab} class="mb-4" />

<Deferred data={['rows', 'pagy']}>
  {#snippet fallback()}
    <DataTableSkeleton
      headers={[
        'Person',
        'Approved / line',
        'Not yet approved',
        'Line lowered',
        'Submission waiting',
        'Flight check',
        'Claim',
      ]}
    />
  {/snippet}
  <DataTable {columns} data={rows ?? []} {pagy} noun="people" />
</Deferred>

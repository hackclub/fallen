<script lang="ts" module>
  export { default as layout } from '@/layouts/AdminLayout.svelte'
</script>

<script lang="ts">
  import type { ColumnDef } from '@tanstack/table-core'
  import ClaimActions from '@/components/admin/tickets/ClaimActions.svelte'
  import GrantTicketDialog, { type PersonMatch } from '@/components/admin/tickets/GrantTicketDialog.svelte'
  import { Button } from '@/components/admin/ui/button'
  import TicketPlus from '@lucide/svelte/icons/ticket-plus'
  import DataTable from '@/components/admin/DataTable.svelte'
  import DataTableSkeleton from '@/components/admin/DataTableSkeleton.svelte'
  import LinkTabs from '@/components/admin/LinkTabs.svelte'
  import * as Card from '@/components/admin/ui/card'
  import { renderComponent } from '@/components/admin/ui/data-table'
  import Deferred from '@/components/Deferred.svelte'
  import PersonChip from '@/components/review/PersonChip.svelte'
  import { formatDateTime } from '@/lib/format'
  import { adminTicketClaims, adminUser } from '@/routes'
  import type { AdminTicketClaim, AdminTicketGrant, Pagy } from '@/types'

  // Ticket claims (TicketClaim), oldest first, to approve or reject. Who still owes XP or a build is on /admin/tickets.
  let {
    status,
    counts,
    claims,
    grants,
    pagy,
    person_matches,
  }: {
    status: string
    person_matches?: PersonMatch[]
    counts?: Record<string, number>
    claims?: AdminTicketClaim[]
    grants?: AdminTicketGrant[]
    pagy?: Pagy
  } = $props()

  let granting = $state(false)

  const TABS = [
    { value: 'pending', label: 'Waiting' },
    { value: 'approved', label: 'Approved' },
    { value: 'rejected', label: 'Rejected' },
    { value: 'granted', label: 'Granted' },
  ]
  const tabs = $derived(
    TABS.map((t) => ({ ...t, href: adminTicketClaims.index({ query: { status: t.value } }).url })),
  )

  const CLAIMED: Record<string, string> = {
    pending: 'Claimed, waiting',
    approved: 'Claimed',
    rejected: 'Claim rejected',
  }

  // Everyone let qualify without the XP. They only show on the other tabs once they claim from their home page.
  const grantColumns: ColumnDef<AdminTicketGrant>[] = [
    {
      id: 'person',
      header: 'Person',
      cell: ({ row }) =>
        renderComponent(PersonChip, { person: row.original.person, href: adminUser(row.original.person.id) }),
    },
    { id: 'memo', header: 'Memo', cell: ({ row }) => row.original.memo },
    { id: 'by', header: 'Granted by', cell: ({ row }) => row.original.granted_by ?? '' },
    { id: 'when', header: 'Granted', cell: ({ row }) => formatDateTime(row.original.created_at) },
    { id: 'now', header: 'XP now', cell: ({ row }) => String(row.original.xp_now) },
    {
      id: 'claim',
      header: 'Claim',
      cell: ({ row }) => (row.original.claim ? CLAIMED[row.original.claim] : 'Not claimed yet'),
    },
  ]

  const columns: ColumnDef<AdminTicketClaim>[] = $derived([
    {
      id: 'person',
      header: 'Person',
      cell: ({ row }) =>
        renderComponent(PersonChip, { person: row.original.person, href: adminUser(row.original.person.id) }),
    },
    {
      id: 'then',
      header: 'Approved XP / line then',
      cell: ({ row }) => `${row.original.approved_xp} / ${row.original.line}`,
    },
    {
      id: 'owed',
      header: 'Promised',
      cell: ({ row }) =>
        [
          row.original.owed_xp ? `${row.original.owed_xp} XP` : '',
          row.original.promised_build ? 'a build' : '',
        ]
          .filter(Boolean)
          .join(' + '),
    },
    { id: 'signed', header: 'Signed as', cell: ({ row }) => row.original.signed_email ?? '' },
    { id: 'now', header: 'XP now', cell: ({ row }) => String(row.original.xp_now) },
    { id: 'when', header: 'Claimed', cell: ({ row }) => formatDateTime(row.original.created_at) },
    ...(status === 'approved'
      ? [
          {
            id: 'by',
            header: 'Approved',
            cell: ({ row }) =>
              row.original.granted
                ? `Granted: ${row.original.memo}`
                : row.original.auto_approved
                  ? 'Automatically'
                  : 'By staff',
          } satisfies ColumnDef<AdminTicketClaim>,
          {
            id: 'attend',
            header: 'Attend',
            cell: ({ row }) =>
              row.original.attend_added_at
                ? `Added ${formatDateTime(row.original.attend_added_at)}`
                : (row.original.attend_error ?? 'Sending...'),
          } satisfies ColumnDef<AdminTicketClaim>,
        ]
      : []),
    { id: 'actions', header: '', cell: ({ row }) => renderComponent(ClaimActions, { claim: row.original }) },
  ])
</script>

<svelte:head><title>Ticket claims · Fallen Admin</title></svelte:head>

<div class="mb-5 flex flex-wrap items-start justify-between gap-3">
  <div class="max-w-3xl">
    <h1 class="text-2xl font-semibold tracking-tight">Ticket claims</h1>
    <p class="text-sm text-muted-foreground">
      People who reached their line and claimed a ticket to Shenzhen. Anyone short of 1000 XP or without an
      approved build signed a promise to finish. Claims with 750 approved XP behind them, or from someone
      granted a ticket, approve themselves. Approving one adds them to the event on Attend.
    </p>
  </div>
  <Button onclick={() => (granting = true)}><TicketPlus data-icon="inline-start" /> Grant a ticket</Button>
</div>

<GrantTicketDialog bind:open={granting} matches={person_matches} />

<div class="mb-6 grid gap-4 sm:grid-cols-4">
  {#each TABS as t (t.value)}
    <Card.Root>
      <Card.Header>
        <Card.Description>{t.label}</Card.Description>
        <Card.Title class="font-mono text-2xl">{counts ? (counts[t.value] ?? 0) : '...'}</Card.Title>
      </Card.Header>
    </Card.Root>
  {/each}
</div>

<LinkTabs {tabs} active={status} class="mb-4" />

{#if status === 'granted'}
  <Deferred data={['grants', 'pagy']}>
    {#snippet fallback()}
      <DataTableSkeleton headers={['Person', 'Memo', 'Granted by', 'Granted', 'XP now', 'Claim']} />
    {/snippet}
    <DataTable columns={grantColumns} data={grants ?? []} {pagy} noun="grants" />
  </Deferred>
{:else}
  <Deferred data={['claims', 'pagy']}>
    {#snippet fallback()}
      <DataTableSkeleton
        headers={['Person', 'Approved XP / line then', 'Promised', 'Signed as', 'XP now', 'Claimed', '']}
      />
    {/snippet}
    <DataTable {columns} data={claims ?? []} {pagy} noun="claims" />
  </Deferred>
{/if}

<script lang="ts" module>
  export { default as layout } from '@/layouts/AdminLayout.svelte'
</script>

<script lang="ts">
  import Link from '@/components/Link.svelte'
  import type { ColumnDef } from '@tanstack/table-core'
  import DataTable from '@/components/admin/DataTable.svelte'
  import DataTableSkeleton from '@/components/admin/DataTableSkeleton.svelte'
  import GrantActions from '@/components/admin/grants/GrantActions.svelte'
  import HcbGrantActions from '@/components/admin/grants/HcbGrantActions.svelte'
  import HcbGrantLedger from '@/components/admin/grants/HcbGrantLedger.svelte'
  import PayoutStatus from '@/components/admin/grants/PayoutStatus.svelte'
  import LinkTabs from '@/components/admin/LinkTabs.svelte'
  import TabCount from '@/components/admin/TabCount.svelte'
  import * as Alert from '@/components/admin/ui/alert'
  import { Button } from '@/components/admin/ui/button'
  import { renderComponent } from '@/components/admin/ui/data-table'
  import Deferred from '@/components/Deferred.svelte'
  import PersonChip from '@/components/review/PersonChip.svelte'
  import PayoutRecipient from '@/components/admin/grants/PayoutRecipient.svelte'
  import SendReceipt from '@/components/admin/grants/SendReceipt.svelte'
  import { formatDate, formatDateTime, timeAgo } from '@/lib/format'
  import { alsoReload, inFlight, poll, send, settle } from '@/lib/grantSends.svelte'
  import { money } from '@/lib/submission'
  import { router } from '@inertiajs/svelte'
  import { adminFlag, adminGrants, hcbConnectAdminGrants, hcbSyncAdminGrants } from '@/routes'
  import type { AdminGrantPayout, AdminHcbOrgGrant, Pagy } from '@/types'

  type Ledger = {
    mismatch_count: number
    mismatches: {
      person: { id: string; name: string; avatar: string }
      email: string
      hcb_cents: number
      fallen_cents: number
    }[]
    unmatched_count: number
    hcb_total_cents: number
    hcb_balance_cents: number
    expiring_count: number
  }

  let {
    payouts,
    grants,
    pagy,
    totals,
    watched,
    ready,
    ledger,
    tab,
    hcb,
  }: {
    payouts?: AdminGrantPayout[]
    grants?: AdminHcbOrgGrant[]
    pagy?: Pagy
    totals?: {
      to_send: number
      to_send_count: number
      ready_count: number
      sending: number
      sending_count: number
      sent: number
    }
    watched?: AdminGrantPayout[]
    ready?: AdminGrantPayout[]
    ledger?: Ledger
    tab: string
    hcb: {
      configured: boolean
      connected: boolean
      expires_at: string | null
      connected_by: { name: string; avatar: string } | null
      writes: boolean
      automatic: boolean
      flag: string
      checked_at: string | null
      check_error: string | null
    }
  } = $props()

  const tabs = [
    { value: 'unsent', label: 'To send' },
    { value: 'sending', label: 'In progress' },
    { value: 'sent', label: 'Sent' },
    { value: 'all', label: 'All' },
    { value: 'hcb', label: 'On HCB' },
  ].map((t) => ({
    ...t,
    href: adminGrants.index({ query: t.value === 'unsent' ? {} : { tab: t.value } }).url,
  }))

  const canSend = $derived(hcb.configured && hcb.connected)
  // A send or check pressed here runs as a job: check back until it lands.
  $effect(() => {
    if (!inFlight.size) return
    const timer = setInterval(poll, 1500)
    return () => clearInterval(timer)
  })
  $effect(() => {
    if (watched) settle(watched)
  })
  const counts = $derived({ unsent: totals?.to_send_count, sending: totals?.sending_count })

  // Review and send, on any tab: everything waiting that hasn't failed, fetched from the server on hover or press
  // (not just this page's rows), minus anything already pressed.
  const batch = $derived((ready ?? []).filter((p) => !inFlight.has(p.id)))
  let loadingReady = $state(false)
  let openWhenLoaded = false
  const loadReady = () => {
    if (loadingReady) return
    loadingReady = true
    router.reload({
      only: ['ready'],
      onSuccess: () => alsoReload.add('ready'),
      onFinish: () => {
        loadingReady = false
        if (openWhenLoaded) batchOpen = batch.length > 0
        openWhenLoaded = false
      },
    })
  }
  // Opens at once when hovering already fetched the list (it stays fresh: polls reload it while sends land).
  const reviewAndSend = () => {
    if (ready && !loadingReady) batchOpen = batch.length > 0
    else {
      openWhenLoaded = true
      loadReady()
    }
  }
  let batchOpen = $state(false)

  const checkNow = () => router.post(hcbSyncAdminGrants().url, {}, { preserveScroll: true })

  const grantColumns: ColumnDef<AdminHcbOrgGrant>[] = [
    {
      id: 'person',
      header: 'To',
      cell: ({ row }) =>
        row.original.person
          ? renderComponent(PersonChip, { person: row.original.person })
          : row.original.email,
    },
    { accessorKey: 'email', header: 'HCB email' },
    { id: 'purpose', header: 'Purpose', cell: ({ row }) => row.original.purpose ?? '' },
    { id: 'given', header: 'Given', cell: ({ row }) => money(row.original.amount_cents) },
    {
      id: 'left',
      header: 'Left',
      cell: ({ row }) => (row.original.balance_cents === null ? '' : money(row.original.balance_cents)),
    },
    {
      id: 'status',
      header: 'Status',
      cell: ({ row }) =>
        row.original.status === 'active' && row.original.expires_on
          ? `active until ${formatDate(row.original.expires_on)}`
          : row.original.status,
    },
    {
      id: 'ledger',
      header: 'Ledger',
      cell: ({ row }) => renderComponent(HcbGrantLedger, { grant: row.original }),
    },
    {
      id: 'actions',
      header: '',
      cell: ({ row }) => renderComponent(HcbGrantActions, { grant: row.original }),
    },
  ]

  const columns: ColumnDef<AdminGrantPayout>[] = $derived([
    {
      id: 'recipient',
      header: 'To',
      cell: ({ row }) => renderComponent(PayoutRecipient, { payout: row.original }),
    },
    {
      id: 'amount',
      header: 'Amount',
      meta: { class: 'text-right tabular-nums' },
      cell: ({ row }) => money(row.original.amount_cents),
    },
    {
      id: 'status',
      header: 'Status',
      cell: ({ row }) => renderComponent(PayoutStatus, { payout: row.original }),
    },
    {
      id: 'when',
      header: '',
      meta: { class: 'text-muted-foreground' },
      cell: ({ row }) =>
        row.original.sent_at
          ? formatDateTime(row.original.sent_at)
          : `approved ${timeAgo(row.original.created_at)}`,
    },
    {
      id: 'actions',
      header: '',
      cell: ({ row }) => renderComponent(GrantActions, { payout: row.original, canSend }),
    },
  ])
</script>

<svelte:head><title>Grants · Fallen Admin</title></svelte:head>

<div class="mb-6 flex flex-wrap items-center justify-between gap-x-6 gap-y-2">
  <h1 class="text-2xl font-semibold tracking-tight">Grants</h1>
  {#if hcb.connected}
    <div class="flex flex-wrap items-center gap-x-4 gap-y-1 text-sm text-muted-foreground">
      <span class="inline-flex items-center gap-1.5"
        ><span class="size-1.5 rounded-full bg-emerald-500"></span>HCB connected</span
      >
      <Link href={adminFlag(hcb.flag).url} class="hover:text-foreground hover:underline"
        >{hcb.automatic ? 'Sends on approval' : 'Sends by hand'}</Link
      >
      <span title={hcb.check_error ?? undefined} class={hcb.check_error ? 'text-red-600' : ''}
        >{hcb.check_error
          ? 'Last check failed'
          : hcb.checked_at
            ? `Checked ${timeAgo(hcb.checked_at)}`
            : 'Never checked'}</span
      >
      <Button size="sm" variant="ghost" onclick={checkNow}>Check now</Button>
    </div>
  {/if}
</div>

{#if !hcb.configured}
  <Alert.Root class="mb-6">
    <Alert.Title>HCB isn't set up</Alert.Title>
    <Alert.Description>Set HCB_CLIENT_ID, HCB_CLIENT_SECRET and HCB_ORGANIZATION_ID.</Alert.Description>
  </Alert.Root>
{:else if !hcb.connected}
  <Alert.Root class="mb-6">
    <Alert.Title>HCB isn't connected</Alert.Title>
    <Alert.Description>
      <Button size="sm" class="mt-1" href={hcbConnectAdminGrants().url}>Connect HCB</Button>
    </Alert.Description>
  </Alert.Root>
{/if}
{#if hcb.configured && !hcb.writes}
  <p class="mb-6 text-sm text-amber-600">Test mode: sends are logged, not made.</p>
{/if}

{#if hcb.connected}
  <Deferred data="ledger">
    {#snippet fallback()}{/snippet}
    {#if ledger && (ledger.mismatch_count > 0 || ledger.unmatched_count > 0)}
      <Alert.Root variant="destructive" class="mb-6">
        <Alert.Title>
          {ledger.mismatch_count > 0
            ? `HCB and Fallen disagree about ${ledger.mismatch_count} ${ledger.mismatch_count === 1 ? 'person' : 'people'}`
            : `${ledger.unmatched_count} card ${ledger.unmatched_count === 1 ? 'grant goes' : 'grants go'} to emails no Fallen account has`}
        </Alert.Title>
        <Alert.Description>
          {#if ledger.mismatches.length}
            <ul class="mt-1 space-y-1">
              {#each ledger.mismatches as row (row.person.id)}
                <li class="flex flex-wrap items-center gap-2">
                  <PersonChip person={row.person} />
                  <span class="tabular-nums"
                    >HCB {money(row.hcb_cents)}, Fallen {money(row.fallen_cents)}</span
                  >
                </li>
              {/each}
            </ul>
          {/if}
          <p class="mt-1">
            Their payouts wait until it matches.
            {#if ledger.unmatched_count > 0 && tab !== 'hcb'}
              <Link href={tabs[3].href} class="underline">See On HCB</Link>
            {/if}
          </p>
        </Alert.Description>
      </Alert.Root>
    {/if}
  </Deferred>
{/if}

{#if totals}
  <div class="mb-6 flex flex-wrap items-center justify-between gap-4 rounded-xl border bg-card px-5 py-4">
    {#if totals.to_send_count}
      <div>
        <div class="text-3xl font-semibold tracking-tight tabular-nums">{money(totals.to_send)}</div>
        <div class="text-sm text-muted-foreground">
          {totals.to_send_count}
          {totals.to_send_count === 1 ? 'person' : 'people'} waiting{totals.sending
            ? ` · ${money(totals.sending)} on its way`
            : ''}{totals.sent ? ` · ${money(totals.sent)} sent so far` : ''}
        </div>
      </div>
      {#if canSend && totals.ready_count}
        <Button onpointerenter={() => ready || loadReady()} onclick={reviewAndSend}
          >Review and send{totals.ready_count < totals.to_send_count ? ` ${totals.ready_count}` : ''}</Button
        >
        <SendReceipt payouts={batch} bind:open={batchOpen} onconfirm={() => send(batch)} />
      {/if}
    {:else}
      <div>
        <div class="text-base font-medium">
          {totals.sending_count ? 'Nothing left to send' : "Everyone's been paid"}
        </div>
        <div class="text-sm text-muted-foreground tabular-nums">
          {totals.sending ? `${money(totals.sending)} on its way · ` : ''}{money(totals.sent)} sent so far
        </div>
      </div>
    {/if}
  </div>
{/if}

<LinkTabs {tabs} active={tab} class="mb-4">
  {#snippet badge(value)}
    {#if value === 'unsent' || value === 'sending'}
      <TabCount
        id="Admin/Grants {value}"
        count={counts[value]}
        morph
        class={value === 'sending' && counts.sending
          ? 'bg-sky-100 text-sky-700 dark:bg-sky-950 dark:text-sky-300'
          : undefined}
      />
    {/if}
  {/snippet}
</LinkTabs>

{#if tab === 'hcb'}
  {#if hcb.connected}
    <Deferred data="ledger">
      {#snippet fallback()}<div class="mb-4 h-5"></div>{/snippet}
      {#if ledger}
        <div class="mb-4 flex flex-wrap gap-x-6 gap-y-1 text-sm text-muted-foreground">
          <span
            ><span class="text-foreground tabular-nums">{money(ledger.hcb_total_cents)}</span> given on HCB</span
          >
          <span
            ><span class="text-foreground tabular-nums">{money(ledger.hcb_balance_cents)}</span> unspent on live
            cards</span
          >
          {#if ledger.expiring_count}<span class="text-amber-600"
              >{ledger.expiring_count} with money left expire this week</span
            >{/if}
        </div>
      {/if}
    </Deferred>
  {/if}
  <Deferred data={['grants', 'pagy']}>
    {#snippet fallback()}
      <DataTableSkeleton headers={['To', 'HCB email', 'Purpose', 'Given', 'Left', 'Status', 'Ledger', '']} />
    {/snippet}
    <DataTable columns={grantColumns} data={grants ?? []} {pagy} noun="card grants" />
  </Deferred>
{:else}
  <Deferred data={['payouts', 'pagy']}>
    {#snippet fallback()}
      <DataTableSkeleton headers={['To', 'Amount', 'Status', '', '']} />
    {/snippet}
    <DataTable
      {columns}
      data={payouts ?? []}
      {pagy}
      noun="payouts"
      empty={tab === 'unsent'
        ? 'Nobody is waiting.'
        : tab === 'sending'
          ? 'Nothing is on its way.'
          : undefined}
    />
  </Deferred>
{/if}

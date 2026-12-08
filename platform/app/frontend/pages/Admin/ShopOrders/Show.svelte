<script lang="ts" module>
  export { default as layout } from '@/layouts/AdminLayout.svelte'
</script>

<script lang="ts">
  import { router, useForm } from '@inertiajs/svelte'
  import ArrowLeft from '@lucide/svelte/icons/arrow-left'
  import Check from '@lucide/svelte/icons/check'
  import ChevronLeft from '@lucide/svelte/icons/chevron-left'
  import ChevronRight from '@lucide/svelte/icons/chevron-right'
  import Copy from '@lucide/svelte/icons/copy'
  import ExternalLink from '@lucide/svelte/icons/external-link'
  import Plane from '@lucide/svelte/icons/plane'
  import RefreshCw from '@lucide/svelte/icons/refresh-cw'
  import Send from '@lucide/svelte/icons/send'
  import Link from '@/components/Link.svelte'
  import { agePill, CATEGORY_LABELS, STATUS_LABELS } from '@/components/admin/shop/shop'
  import * as AlertDialog from '@/components/admin/ui/alert-dialog'
  import { Badge } from '@/components/admin/ui/badge'
  import { Button } from '@/components/admin/ui/button'
  import * as Card from '@/components/admin/ui/card'
  import { Kbd } from '@/components/admin/ui/kbd'
  import { Label } from '@/components/admin/ui/label'
  import { Textarea } from '@/components/admin/ui/textarea'
  import { formatDateTime } from '@/lib/format'
  import {
    addressAdminShopOrder,
    adminShopOrder,
    adminShopOrders,
    adminUser,
    cancelAdminShopOrder,
    declineCancelAdminShopOrder,
    dropAdminShopOrder,
    markSentAdminShopOrder,
    reopenAdminShopOrder,
    sendGrantAdminShopOrder,
  } from '@/routes'
  import type { AdminShopOrderDetail } from '@/types'

  type Queue = { position: number; total: number; previous: string | null; next: string | null }
  type Can = {
    mark_sent: boolean
    reopen: boolean
    cancel: boolean
    drop: boolean
    decline_cancel: boolean
    address: boolean
    send_grant: boolean
  }

  let { order, queue, can }: { order: AdminShopOrderDetail; queue: Queue | null; can: Can } = $props()

  const ADDRESS_LINES: { key: string; label: string }[] = [
    { key: 'name', label: 'Name' },
    { key: 'line_1', label: 'Line 1' },
    { key: 'line_2', label: 'Line 2' },
    { key: 'city', label: 'City' },
    { key: 'state', label: 'State' },
    { key: 'postal_code', label: 'Postcode' },
    { key: 'country', label: 'Country' },
    { key: 'phone', label: 'Phone' },
  ]

  const GRANT_LABELS: Record<string, string> = {
    pending: 'Not sent yet',
    sending: 'Sending',
    sent: 'Sent',
    failed: 'Failed',
    skipped: 'Not sent, fulfilled by hand',
  }

  const STATUS_TONES: Record<string, string> = {
    pending: 'bg-amber-400 text-amber-950',
    sent: 'bg-emerald-500 text-white',
    cancelled: 'bg-rose-500 text-white',
    dropped: 'bg-rose-500 text-white',
  }

  // svelte-ignore state_referenced_locally
  const noteForm = useForm({ staff_note: order.staff_note ?? '' })
  let sendNote = $state('')
  let busy = $state(false)
  let confirm = $state<'cancel' | 'drop' | null>(null)
  let copied = $state<string | null>(null)
  let copyTimer = 0

  const age = $derived(agePill(order.created_at))
  const late = $derived(order.status === 'pending' && age.late)
  const lines = $derived.by(() => {
    const address = order.address
    if (!address) return []
    const name = [address.first_name, address.last_name].filter(Boolean).join(' ')
    return ADDRESS_LINES.map((line) => ({
      ...line,
      value: line.key === 'name' ? name : (address[line.key] ?? ''),
    })).filter((line) => line.value)
  })
  const noteChanged = $derived(noteForm.staff_note !== (order.staff_note ?? ''))

  async function copy(key: string, text: string) {
    await navigator.clipboard.writeText(text)
    copied = key
    clearTimeout(copyTimer)
    copyTimer = window.setTimeout(() => (copied = null), 1400)
  }

  function post(url: string, data: Record<string, string> = {}) {
    busy = true
    router.post(url, data, { preserveScroll: true, onFinish: () => ((busy = false), (confirm = null)) })
  }

  function saveNote(event: SubmitEvent) {
    event.preventDefault()
    noteForm
      .transform((data) => ({ order: data }))
      .patch(adminShopOrder(order.id).url, { preserveScroll: true })
  }

  // Arrow keys move along the queue, unless someone is typing.
  function onKeydown(event: KeyboardEvent) {
    if (!queue || event.metaKey || event.ctrlKey || event.altKey) return
    const target = event.target as HTMLElement
    if (target.closest('input, textarea, select, [contenteditable="true"]')) return
    const id = event.key === 'ArrowLeft' ? queue.previous : event.key === 'ArrowRight' ? queue.next : null
    if (!id) return
    event.preventDefault()
    router.visit(adminShopOrder(id).url, { replace: true, preserveScroll: true })
  }
</script>

<svelte:window onkeydown={onKeydown} />

<svelte:head><title>{order.item.name} for {order.buyer.name} · Shop orders · Fallen Admin</title></svelte:head
>

<div class="mb-4 flex flex-wrap items-center justify-between gap-3">
  <Link
    href={adminShopOrders.index({
      query: order.status === 'pending' ? {} : { tab: order.status === 'sent' ? 'sent' : 'closed' },
    })}
    class="inline-flex items-center gap-1 text-sm text-muted-foreground hover:text-foreground"
  >
    <ArrowLeft class="size-4" /> Shop orders
  </Link>
  {#if queue}
    <div class="flex items-center gap-2 text-sm text-muted-foreground">
      <span class="tabular-nums">{queue.position} of {queue.total} to send</span>
      <Button
        size="icon"
        variant="outline"
        class="size-8"
        disabled={!queue.previous}
        href={queue.previous ? adminShopOrder(queue.previous).url : undefined}
        aria-label="Previous order"
      >
        <ChevronLeft class="size-4" />
      </Button>
      <Button
        size="icon"
        variant="outline"
        class="size-8"
        disabled={!queue.next}
        href={queue.next ? adminShopOrder(queue.next).url : undefined}
        aria-label="Next order"
      >
        <ChevronRight class="size-4" />
      </Button>
      <span class="hidden items-center gap-1 text-xs md:flex"><Kbd>←</Kbd><Kbd>→</Kbd></span>
    </div>
  {/if}
</div>

<div class="grid gap-6 lg:grid-cols-[minmax(0,1fr)_20rem]">
  <div class="space-y-4">
    <section
      class={[
        'relative flex gap-4 overflow-hidden rounded-2xl p-5',
        late ? 'bg-orange-500 text-white' : STATUS_TONES[order.status],
      ]}
    >
      <div class="min-w-0 flex-1">
        <div class="flex flex-wrap items-center gap-2 text-sm font-medium">
          <span class="rounded-full bg-black/10 px-2.5 py-0.5">{STATUS_LABELS[order.status]}</span>
          <span class="rounded-full bg-black/10 px-2.5 py-0.5"
            >{CATEGORY_LABELS[order.category] ?? order.category}</span
          >
          {#if order.status === 'pending'}
            <span class="rounded-full bg-black/10 px-2.5 py-0.5">Waiting {age.label}</span>
          {/if}
        </div>
        <h1 class="mt-4 flex items-baseline gap-3 text-2xl font-semibold tracking-tight">
          <span class="font-mono text-4xl font-bold tabular-nums">{order.quantity}×</span>
          <span class="min-w-0">{order.item.name}</span>
        </h1>
        {#if order.options.length}
          <p class="mt-2 text-lg font-medium">{order.options.join(', ')}</p>
        {/if}
        <p class="mt-2 text-sm opacity-80">
          {order.total} XP{order.quantity > 1 ? ` (${order.unit_price} each)` : ''} · ordered {formatDateTime(
            order.created_at,
          )}
        </p>
      </div>
      {#if order.item.image_url}
        <img
          src={order.item.image_url}
          alt=""
          class="-my-2 -mr-2 size-32 shrink-0 self-center object-contain drop-shadow-lg"
        />
      {/if}
    </section>

    {#if order.cancel_requested}
      <Card.Root class="border-sky-500/50 bg-sky-500/5">
        <Card.Header>
          <Card.Title>They asked to cancel</Card.Title>
          <Card.Description>{formatDateTime(order.cancel_requested_at)}</Card.Description>
        </Card.Header>
        <Card.Content class="space-y-4">
          <blockquote class="border-l-2 border-sky-500 pl-3 text-sm whitespace-pre-line">
            {order.cancel_reason}
          </blockquote>
          <div class="flex flex-wrap gap-2">
            {#if can.cancel}
              <Button size="sm" disabled={busy} onclick={() => post(cancelAdminShopOrder(order.id).url)}>
                Cancel it and give the XP back
              </Button>
            {/if}
            {#if can.decline_cancel}
              <Button
                size="sm"
                variant="outline"
                disabled={busy}
                onclick={() => post(declineCancelAdminShopOrder(order.id).url)}
              >
                Keep the order
              </Button>
            {/if}
          </div>
          <p class="text-xs text-muted-foreground">They get a Slack message either way.</p>
        </Card.Content>
      </Card.Root>
    {/if}

    {#if order.item.ships}
      <Card.Root>
        <Card.Header class="flex flex-row items-center justify-between gap-3 space-y-0">
          <Card.Title>Ship to</Card.Title>
          {#if lines.length}
            <Button
              size="sm"
              variant="outline"
              onclick={() => copy('all', lines.map((line) => line.value).join('\n'))}
            >
              {#if copied === 'all'}<Check data-icon="inline-start" /> Copied{:else}<Copy
                  data-icon="inline-start"
                /> Copy all{/if}
            </Button>
          {/if}
        </Card.Header>
        <Card.Content>
          {#if lines.length}
            <dl class="divide-y divide-border rounded-lg border border-border">
              {#each lines as line (line.key)}
                <div class="flex items-center gap-3 px-3 py-2">
                  <dt class="w-20 shrink-0 text-xs text-muted-foreground">{line.label}</dt>
                  <dd class="min-w-0 flex-1 truncate text-sm">{line.value}</dd>
                  <button
                    type="button"
                    class="shrink-0 rounded p-1 text-muted-foreground transition-colors hover:bg-muted hover:text-foreground"
                    aria-label="Copy {line.label}"
                    onclick={() => copy(line.key, line.value)}
                  >
                    {#if copied === line.key}<Check class="size-3.5 text-emerald-600" />{:else}<Copy
                        class="size-3.5"
                      />{/if}
                  </button>
                </div>
              {/each}
            </dl>
          {:else}
            <p class="text-sm text-muted-foreground">
              {order.address_error ?? 'Getting their address from Hack Club Auth. Reload in a moment.'}
            </p>
          {/if}
          {#if can.address && (order.address_error || !lines.length)}
            <Button
              size="sm"
              variant="outline"
              class="mt-3"
              disabled={busy}
              onclick={() => post(addressAdminShopOrder(order.id).url)}
            >
              <RefreshCw data-icon="inline-start" /> Fetch address again
            </Button>
          {/if}
        </Card.Content>
      </Card.Root>
    {:else if order.grant}
      <Card.Root>
        <Card.Header>
          <Card.Title>HCB card grant</Card.Title>
          <Card.Description>
            ${(order.grant.amount_cents / 100).toFixed(2)} · {GRANT_LABELS[order.grant.status] ??
              order.grant.status}
          </Card.Description>
        </Card.Header>
        <Card.Content class="space-y-3">
          {#if order.grant.error}<p class="text-sm text-destructive">{order.grant.error}</p>{/if}
          <div class="flex flex-wrap gap-2">
            {#if order.grant.hcb_url}
              <Button size="sm" variant="outline" href={order.grant.hcb_url} target="_blank" rel="noopener">
                <ExternalLink data-icon="inline-start" /> On HCB
              </Button>
            {/if}
            {#if can.send_grant}
              <Button size="sm" disabled={busy} onclick={() => post(sendGrantAdminShopOrder(order.id).url)}>
                <Send data-icon="inline-start" />
                {order.grant.status === 'failed' ? 'Check HCB and try again' : 'Send grant'}
              </Button>
            {/if}
          </div>
        </Card.Content>
      </Card.Root>
    {:else}
      <Card.Root>
        <Card.Header>
          <Card.Title>Nothing to post</Card.Title>
          <Card.Description>
            {order.buyer_slack_id ? 'Send it to them on Slack.' : 'They have no Slack account linked.'}
          </Card.Description>
        </Card.Header>
      </Card.Root>
    {/if}

    {#if order.item.description}
      <Card.Root>
        <Card.Header>
          <Card.Title>The item</Card.Title>
          <Card.Description class="whitespace-pre-line">{order.item.description}</Card.Description>
        </Card.Header>
      </Card.Root>
    {/if}

    <Card.Root>
      <Card.Header>
        <Card.Title>Note</Card.Title>
        <Card.Description
          >The buyer sees it on their orders, and it goes in the Slack message when it's sent.</Card.Description
        >
      </Card.Header>
      <Card.Content>
        <form onsubmit={saveNote} class="space-y-2">
          <Textarea
            bind:value={noteForm.staff_note}
            rows={3}
            maxlength={2000}
            placeholder="Tracking number, a code, when it should arrive."
          />
          <Button type="submit" size="sm" variant="outline" disabled={!noteChanged || noteForm.processing}
            >Save note</Button
          >
        </form>
      </Card.Content>
    </Card.Root>
  </div>

  <aside class="space-y-4">
    {#if can.mark_sent || can.reopen || can.cancel || can.drop}
      <Card.Root>
        <Card.Header><Card.Title>Status</Card.Title></Card.Header>
        <Card.Content class="space-y-3">
          {#if can.mark_sent}
            <div class="space-y-1.5">
              <Label for="send-note">Note with it (optional)</Label>
              <Textarea id="send-note" bind:value={sendNote} rows={2} placeholder="Tracking number or code" />
            </div>
            <Button
              class="w-full"
              disabled={busy}
              onclick={() =>
                post(markSentAdminShopOrder(order.id).url, sendNote.trim() ? { note: sendNote.trim() } : {})}
            >
              <Send data-icon="inline-start" /> Mark sent
            </Button>
            <p class="text-xs text-muted-foreground">They get a Slack message saying it's on its way.</p>
          {/if}
          {#if can.reopen}
            <Button
              class="w-full"
              variant="outline"
              disabled={busy}
              onclick={() => post(reopenAdminShopOrder(order.id).url)}
            >
              Back to the queue
            </Button>
            <p class="text-xs text-muted-foreground">For one marked sent by mistake. No message goes out.</p>
          {/if}
          {#if can.cancel && !order.cancel_requested}
            <Button
              class="w-full text-destructive"
              variant="ghost"
              disabled={busy}
              onclick={() => (confirm = 'cancel')}
            >
              Cancel order
            </Button>
          {/if}
          {#if can.drop}
            <Button
              class="w-full text-destructive"
              variant="ghost"
              disabled={busy}
              onclick={() => (confirm = 'drop')}
            >
              <Plane data-icon="inline-start" /> Drop, they didn't qualify
            </Button>
          {/if}
        </Card.Content>
      </Card.Root>
    {/if}

    <Card.Root>
      <Card.Header><Card.Title>Buyer</Card.Title></Card.Header>
      <Card.Content class="space-y-3">
        <Link
          href={adminUser(order.buyer.id)}
          prefetch
          cacheFor="10s"
          class="group flex items-center gap-2.5"
        >
          <img src={order.buyer.avatar} alt="" class="size-9 rounded-full bg-muted object-cover" />
          <span class="font-medium group-hover:underline">{order.buyer.name}</span>
        </Link>
        {#if order.buyer_slack_id}
          <Button
            size="sm"
            variant="outline"
            href="https://hackclub.slack.com/team/{order.buyer_slack_id}"
            target="_blank"
            rel="noreferrer"
          >
            Slack <ExternalLink data-icon="inline-end" />
          </Button>
        {:else}
          <Badge variant="secondary">No Slack</Badge>
        {/if}
      </Card.Content>
    </Card.Root>

    <Card.Root>
      <Card.Header><Card.Title>History</Card.Title></Card.Header>
      <Card.Content>
        <ol class="space-y-3 border-l border-border pl-4 text-sm">
          <li>
            <p class="font-medium">Ordered</p>
            <p class="text-xs text-muted-foreground">{formatDateTime(order.created_at)}</p>
          </li>
          {#if order.flights_confirmed_at}
            <li>
              <p class="font-medium">Said they're coming (flight booked or confident)</p>
              <p class="text-xs text-muted-foreground">{formatDateTime(order.flights_confirmed_at)}</p>
            </li>
          {/if}
          {#if order.cancel_requested_at}
            <li>
              <p class="font-medium">Asked to cancel</p>
              <p class="text-xs text-muted-foreground">{formatDateTime(order.cancel_requested_at)}</p>
            </li>
          {/if}
          {#if order.sent_at}
            <li>
              <p class="font-medium">Sent{order.sent_by ? ` by ${order.sent_by.name}` : ''}</p>
              <p class="text-xs text-muted-foreground">{formatDateTime(order.sent_at)}</p>
            </li>
          {/if}
          {#if order.closed_at}
            <li>
              <p class="font-medium">
                {STATUS_LABELS[order.status]}{order.closed_by ? ` by ${order.closed_by.name}` : ''}
              </p>
              <p class="text-xs text-muted-foreground">{formatDateTime(order.closed_at)}</p>
            </li>
          {/if}
        </ol>
      </Card.Content>
    </Card.Root>
  </aside>
</div>

<AlertDialog.Root open={confirm !== null} onOpenChange={(open) => !open && (confirm = null)}>
  <AlertDialog.Content>
    <AlertDialog.Header>
      <AlertDialog.Title>{confirm === 'drop' ? 'Drop this order?' : 'Cancel this order?'}</AlertDialog.Title>
      <AlertDialog.Description>
        {confirm === 'drop'
          ? `${order.buyer.name} didn't qualify, so the order costs them nothing. They get a Slack message.`
          : `${order.total} XP goes back to ${order.buyer.name}'s balance and the stock goes back up. They get a Slack message. This can't be undone.`}
      </AlertDialog.Description>
    </AlertDialog.Header>
    <AlertDialog.Footer>
      <AlertDialog.Cancel>Keep it</AlertDialog.Cancel>
      <AlertDialog.Action
        disabled={busy}
        onclick={() =>
          post(confirm === 'drop' ? dropAdminShopOrder(order.id).url : cancelAdminShopOrder(order.id).url)}
      >
        {confirm === 'drop' ? 'Drop it' : 'Cancel order'}
      </AlertDialog.Action>
    </AlertDialog.Footer>
  </AlertDialog.Content>
</AlertDialog.Root>

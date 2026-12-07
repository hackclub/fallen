<script lang="ts" module>
  export { default as layout } from '@/layouts/AdminLayout.svelte'
</script>

<script lang="ts">
  import { router } from '@inertiajs/svelte'
  import Ban from '@lucide/svelte/icons/ban'
  import CircleCheck from '@lucide/svelte/icons/circle-check'
  import Clock from '@lucide/svelte/icons/clock'
  import MessageCircleQuestion from '@lucide/svelte/icons/message-circle-question'
  import Package from '@lucide/svelte/icons/package'
  import Plane from '@lucide/svelte/icons/plane'
  import Link from '@/components/Link.svelte'
  import Pagination from '@/components/Pagination.svelte'
  import EmptyState from '@/components/admin/EmptyState.svelte'
  import { agePill, daysSince, STATUS_LABELS } from '@/components/admin/shop/shop'
  import * as AlertDialog from '@/components/admin/ui/alert-dialog'
  import { Badge } from '@/components/admin/ui/badge'
  import { Button } from '@/components/admin/ui/button'
  import { formatDate } from '@/lib/format'
  import { adminShopItems, adminShopOrder, adminShopOrders, dropUnqualifiedAdminShopOrders } from '@/routes'
  import type { AdminShopOrder, Pagy } from '@/types'

  type Tab = 'pending' | 'cancel' | 'sent' | 'closed'

  let {
    tab,
    counts,
    oldest_pending_at,
    can_drop_unqualified,
    orders,
    pagy,
  }: {
    tab: Tab
    counts?: { pending: number; sent: number; closed: number; cancel: number }
    oldest_pending_at?: string | null
    can_drop_unqualified: boolean
    orders?: AdminShopOrder[]
    pagy?: Pagy
  } = $props()

  const TABS: { value: Tab; label: string; hint: string; icon: typeof Clock; tone: string }[] = [
    {
      value: 'pending',
      label: 'To send',
      hint: 'Waiting on staff',
      icon: Clock,
      tone: 'bg-amber-400 text-amber-950',
    },
    {
      value: 'cancel',
      label: 'Cancel requests',
      hint: 'Buyers asking to cancel',
      icon: MessageCircleQuestion,
      tone: 'bg-sky-500 text-white',
    },
    {
      value: 'sent',
      label: 'Sent',
      hint: 'On their way or with them',
      icon: CircleCheck,
      tone: 'bg-emerald-500 text-white',
    },
    {
      value: 'closed',
      label: 'Cancelled',
      hint: 'Cancelled or dropped',
      icon: Ban,
      tone: 'bg-rose-500 text-white',
    },
  ]

  let confirmDrop = $state(false)
  let dropping = $state(false)

  const oldest = $derived(oldest_pending_at ? daysSince(oldest_pending_at) : null)

  function dropUnqualified() {
    dropping = true
    router.post(
      dropUnqualifiedAdminShopOrders().url,
      {},
      { onFinish: () => ((dropping = false), (confirmDrop = false)) },
    )
  }
</script>

<svelte:head><title>Shop orders · Fallen Admin</title></svelte:head>

<div class="mb-5 flex flex-wrap items-end justify-between gap-3">
  <div>
    <div class="flex flex-wrap items-center gap-3">
      <h1 class="text-2xl font-semibold tracking-tight">Shop orders</h1>
      {#if oldest !== null}
        <span
          class={[
            'rounded-full px-2.5 py-0.5 text-xs font-medium',
            oldest >= 7
              ? 'bg-orange-500 text-white'
              : oldest >= 3
                ? 'bg-amber-400/90 text-amber-950'
                : 'bg-muted text-muted-foreground',
          ]}
        >
          Oldest waiting {oldest === 0 ? 'since today' : `${oldest} ${oldest === 1 ? 'day' : 'days'}`}
        </span>
      {/if}
    </div>
    <p class="text-sm text-muted-foreground">Send what people bought, and answer requests to cancel.</p>
  </div>
  <div class="flex flex-wrap gap-2">
    {#if can_drop_unqualified}
      <AlertDialog.Root bind:open={confirmDrop}>
        <AlertDialog.Trigger>
          {#snippet child({ props })}
            <Button {...props} size="sm" variant="outline"
              ><Plane data-icon="inline-start" /> Drop unqualified</Button
            >
          {/snippet}
        </AlertDialog.Trigger>
        <AlertDialog.Content>
          <AlertDialog.Header>
            <AlertDialog.Title>Drop event orders of people who didn't qualify?</AlertDialog.Title>
            <AlertDialog.Description>
              Every event order still to send, from someone whose pet didn't reach its final form, is dropped.
              It costs them nothing and each gets a Slack message.
            </AlertDialog.Description>
          </AlertDialog.Header>
          <AlertDialog.Footer>
            <AlertDialog.Cancel>Cancel</AlertDialog.Cancel>
            <AlertDialog.Action onclick={dropUnqualified} disabled={dropping}>Drop them</AlertDialog.Action>
          </AlertDialog.Footer>
        </AlertDialog.Content>
      </AlertDialog.Root>
    {/if}
    <Button size="sm" variant="outline" href={adminShopItems.index().url}>Shop items</Button>
  </div>
</div>

<nav class="mb-6 grid grid-cols-2 gap-3 md:grid-cols-4" aria-label="Order status">
  {#each TABS as t (t.value)}
    {@const current = t.value === tab}
    {@const count = counts ? counts[t.value] : null}
    <Link
      href={adminShopOrders.index({ query: t.value === 'pending' ? {} : { tab: t.value } })}
      preserveScroll
      prefetch
      cacheFor="10s"
      aria-current={current ? 'page' : undefined}
      class={[
        'flex items-center gap-3 rounded-xl border p-3.5 transition-[background-color,border-color,transform] duration-200',
        current
          ? `${t.tone} border-transparent shadow-sm`
          : 'border-border bg-card hover:-translate-y-0.5 hover:bg-muted/50',
      ]}
    >
      <span
        class={['grid size-9 shrink-0 place-items-center rounded-full', current ? 'bg-black/10' : 'bg-muted']}
      >
        <t.icon class="size-4" />
      </span>
      <span class="min-w-0">
        <span class="flex items-baseline gap-2">
          <span class="text-sm font-medium">{t.label}</span>
          <span class="font-mono text-lg font-semibold tabular-nums">{count ?? '...'}</span>
        </span>
        <span
          class={['block truncate text-xs max-sm:hidden', current ? 'opacity-80' : 'text-muted-foreground']}
        >
          {t.hint}
        </span>
      </span>
    </Link>
  {/each}
</nav>

{#if orders && orders.length === 0}
  <EmptyState
    icon={Package}
    title={tab === 'pending'
      ? 'Nothing to send'
      : tab === 'cancel'
        ? 'No requests to cancel'
        : 'Nothing here'}
    description={tab === 'pending' ? 'New orders show up here, oldest first.' : undefined}
  />
{:else if orders}
  <ul class="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
    {#each orders as order (order.id)}
      {@const age = agePill(order.created_at)}
      {@const waiting = order.status === 'pending'}
      <li>
        <Link
          href={adminShopOrder(order.id)}
          prefetch
          cacheFor="10s"
          class={[
            'group relative flex h-full gap-3 overflow-hidden rounded-xl border p-4 transition-[background-color,transform] duration-200 hover:-translate-y-0.5',
            waiting && age.late
              ? 'border-transparent bg-orange-500 text-white'
              : 'border-border bg-card hover:bg-muted/40',
          ]}
        >
          <div class="min-w-0 flex-1">
            <div class="flex items-center gap-2">
              <img
                src={order.buyer.avatar}
                alt=""
                class="size-6 shrink-0 rounded-full bg-muted object-cover"
              />
              <span class="truncate text-sm font-medium">{order.buyer.name}</span>
              {#if waiting}
                <span
                  class={[
                    'ml-auto shrink-0 rounded-full px-2 py-0.5 text-[11px] font-medium',
                    age.late ? 'bg-white/20 text-white' : age.tone,
                  ]}>{age.label}</span
                >
              {:else}
                <span class="ml-auto shrink-0 text-xs opacity-70">{STATUS_LABELS[order.status]}</span>
              {/if}
            </div>
            <p class="mt-3 flex items-baseline gap-2">
              <span class="font-mono text-2xl font-bold tabular-nums">{order.quantity}×</span>
              <span class="truncate font-medium group-hover:underline">{order.item.name}</span>
            </p>
            {#if order.options.length}
              <p class="mt-1 truncate text-sm font-medium">{order.options.join(', ')}</p>
            {/if}
            <div class="mt-2 flex flex-wrap items-center gap-1.5 text-xs">
              <span class="font-mono tabular-nums opacity-80">{order.total} XP</span>
              <span class="opacity-60">· {formatDate(order.created_at)}</span>
              {#if order.category === 'event'}<Badge variant="outline" class="text-[10px]">Event</Badge>{/if}
              {#if order.item.ships}<Badge variant="outline" class="text-[10px]">Posted</Badge>{/if}
              {#if order.cancel_requested}
                <Badge class="bg-sky-500 text-[10px] text-white hover:bg-sky-500">Wants to cancel</Badge>
              {/if}
            </div>
          </div>
          {#if order.item.image_url}
            <img
              src={order.item.image_url}
              alt=""
              class="-mr-6 -mb-6 size-24 shrink-0 self-end object-contain transition-transform duration-300 group-hover:-rotate-6"
            />
          {/if}
        </Link>
      </li>
    {/each}
  </ul>
  {#if pagy}<Pagination
      {pagy}
      noun="orders"
      class="mt-4 text-muted-foreground"
      buttonClass="rounded-md border px-3 py-1.5 hover:bg-accent disabled:opacity-40"
    />{/if}
{/if}

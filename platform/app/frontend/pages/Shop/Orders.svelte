<script lang="ts" module>
  export { default as layout } from '@/layouts/SkyLayout.svelte'
</script>

<script lang="ts">
  import { page, router } from '@inertiajs/svelte'
  import Link from '@/components/Link.svelte'
  import PageTitle from '@/components/PageTitle.svelte'
  import ItemImage from '@/components/shop/ItemImage.svelte'
  import WalletLine from '@/components/shop/WalletLine.svelte'
  import type { Wallet } from '@/components/shop/wallet'
  import { formatDate } from '@/lib/format'
  import { cancelShopOrder, shop, shopItem } from '@/routes'
  import type { ShopOrder } from '@/types'

  let { orders, wallet }: { orders: ShopOrder[]; wallet: Wallet | null } = $props()

  const lanes = [
    { key: 'pending', title: 'Getting ready', note: "We'll send these soon", dot: 'bg-saffron' },
    { key: 'sent', title: 'Sent', note: 'On their way or with you', dot: 'bg-mint' },
    { key: 'closed', title: 'Cancelled', note: 'These cost you nothing', dot: 'bg-hc-red' },
  ] as const

  const laneOf = (o: ShopOrder) => (o.status === 'pending' || o.status === 'sent' ? o.status : 'closed')
  const byLane = $derived(
    Object.fromEntries(lanes.map((l) => [l.key, orders.filter((o) => laneOf(o) === l.key)])) as Record<
      (typeof lanes)[number]['key'],
      ShopOrder[]
    >,
  )
  const spent = $derived(
    orders.filter((o) => o.status === 'pending' || o.status === 'sent').reduce((sum, o) => sum + o.total, 0),
  )
  const placed = $derived(new URL(page.url, 'http://x').searchParams.get('placed') === '1')

  let asking = $state<string | null>(null)
  let reason = $state('')
  let sending = $state(false)

  function requestCancel(order: ShopOrder) {
    sending = true
    router.post(
      cancelShopOrder(order.id),
      { reason },
      {
        preserveScroll: true,
        onSuccess: () => {
          asking = null
          reason = ''
        },
        onFinish: () => (sending = false),
      },
    )
  }
</script>

<svelte:head><title>Your orders · Shop · Fallen</title></svelte:head>

<PageTitle
  title="Your orders"
  subtitle={orders.length
    ? `${orders.length} ${orders.length === 1 ? 'order' : 'orders'}, ${spent} XP spent.`
    : undefined}
>
  <Link
    href={shop.show()}
    class="inline-flex h-11 items-center rounded-full border border-white/25 bg-white/10 px-5 font-montserrat font-semibold text-cream outline-offset-4 outline-cream hover:bg-white/15 focus-visible:outline-2"
  >
    ‹ Shop
  </Link>
</PageTitle>

{#if placed}
  <p class="placed mb-6 w-fit rounded-full bg-cream px-5 py-2 font-montserrat font-semibold text-slate-ink">
    Ordered! It's in Getting ready.
  </p>
{/if}

{#if wallet}
  <section class="glass mb-8 px-5 py-5 md:px-6" aria-label="Your balance">
    <WalletLine {wallet} />
  </section>
{/if}

{#if orders.length}
  <div class="grid gap-6 lg:grid-cols-3">
    {#each lanes as lane (lane.key)}
      <section class="glass" aria-labelledby="lane-{lane.key}">
        <header class="flex items-center gap-3 border-b border-white/10 px-5 py-4">
          <span class="size-3 rounded-full {lane.dot}" aria-hidden="true"></span>
          <div class="min-w-0 flex-1">
            <h2
              id="lane-{lane.key}"
              class="font-montserrat text-lg font-semibold tracking-[-0.02em] text-white"
            >
              {lane.title}
            </h2>
            <p class="text-sm text-sky-ice/60">{lane.note}</p>
          </div>
          <span class="chip">{byLane[lane.key].length}</span>
        </header>

        {#if byLane[lane.key].length}
          <ul class="divide-y divide-white/10">
            {#each byLane[lane.key] as order (order.id)}
              <li class="px-5 py-4">
                <div class="flex items-center gap-4">
                  <Link href={shopItem(order.item.id)} class="grid size-14 shrink-0 place-items-center">
                    <ItemImage item={order.item} class="max-h-14 max-w-14" />
                  </Link>
                  <div class="min-w-0 flex-1">
                    <p class="truncate font-montserrat font-semibold text-white">
                      {order.quantity > 1 && !order.options.length ? `${order.quantity}× ` : ''}{order.item
                        .name}{order.options.length ? ` (${order.options.join(', ')})` : ''}
                    </p>
                    <p class="text-sm text-sky-ice/60">
                      {order.total} XP · {formatDate(order.sent_at ?? order.closed_at ?? order.created_at)}
                      {#if order.status === 'dropped'}· dropped, you didn't qualify{/if}
                    </p>
                  </div>
                </div>

                {#if order.status === 'sent' && order.staff_note}
                  <p class="mt-3 rounded-sm bg-white/5 px-3 py-2 text-sm whitespace-pre-line text-pale-blue">
                    {order.staff_note}
                  </p>
                {/if}

                {#if order.status === 'pending'}
                  {#if order.cancel_requested}
                    <p class="mt-3"><span class="chip">Cancellation requested</span></p>
                  {:else if asking === order.id}
                    <form
                      class="mt-3 space-y-2"
                      onsubmit={(e) => {
                        e.preventDefault()
                        requestCancel(order)
                      }}
                    >
                      <label class="block text-sm text-pale-blue" for="reason-{order.id}"
                        >Why cancel it?</label
                      >
                      <textarea
                        id="reason-{order.id}"
                        bind:value={reason}
                        rows="2"
                        maxlength="2000"
                        required
                        class="w-full rounded-sm border border-white/20 bg-white/10 px-3 py-2 text-sm text-white placeholder:text-sky-ice/40 focus:border-cream focus:outline-none"
                      ></textarea>
                      <div class="flex gap-2">
                        <button
                          type="submit"
                          disabled={sending || !reason.trim()}
                          class="h-9 cursor-pointer rounded-full bg-cream px-4 font-montserrat text-sm font-semibold text-slate-ink disabled:cursor-not-allowed disabled:opacity-50"
                        >
                          Ask staff
                        </button>
                        <button
                          type="button"
                          class="h-9 cursor-pointer rounded-full px-4 font-montserrat text-sm font-semibold text-cream/80 hover:text-cream"
                          onclick={() => (asking = null)}
                        >
                          Never mind
                        </button>
                      </div>
                    </form>
                  {:else}
                    <button
                      type="button"
                      class="mt-2 cursor-pointer text-sm text-sky-ice/60 underline decoration-dotted underline-offset-4 hover:text-cream"
                      onclick={() => {
                        asking = order.id
                        reason = ''
                      }}
                    >
                      Request cancellation
                    </button>
                  {/if}
                {/if}
              </li>
            {/each}
          </ul>
        {:else}
          <p
            class="m-5 rounded-sm border border-dashed border-white/15 py-6 text-center text-sm text-sky-ice/50"
          >
            Nothing here
          </p>
        {/if}
      </section>
    {/each}
  </div>
{:else}
  <section class="glass px-6 py-16 text-center">
    <p class="font-display text-3xl text-white">No orders yet</p>
    <p class="mt-2 text-pale-blue">That XP won't spend itself.</p>
    <Link href={shop.show()} class="game-btn game-btn-blue mt-6 min-w-40">Go shopping</Link>
  </section>
{/if}

<style>
  .placed {
    animation: placed 0.5s cubic-bezier(0.34, 1.56, 0.64, 1) both;
  }
  @keyframes placed {
    from {
      opacity: 0;
      scale: 0.6;
      rotate: -4deg;
    }
  }
  @media (prefers-reduced-motion: reduce) {
    .placed {
      animation: none;
    }
  }
</style>

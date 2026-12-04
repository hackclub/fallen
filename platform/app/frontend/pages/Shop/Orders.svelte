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
    class="inline-flex h-11 items-center rounded-full border border-gold/60 bg-dark-blue/50 px-5 font-lora font-semibold text-parchment outline-offset-4 outline-gold backdrop-blur-sm transition-colors hover:border-gold hover:bg-dark-blue/70 focus-visible:outline-2"
  >
    ‹ Shop
  </Link>
</PageTitle>

{#if placed}
  <p class="placed mb-6 w-fit rounded-full bg-gold px-5 py-2 font-lora font-bold text-dark-blue">
    Ordered! It's in Getting ready.
  </p>
{/if}

{#if wallet}
  <section
    class="relative mb-10 rounded-xl bg-dark-blue/60 px-6 py-5 outline-1 outline-gold/50 backdrop-blur-sm md:px-8"
    aria-label="Your balance"
  >
    <WalletLine {wallet} />
  </section>
{/if}

{#if orders.length}
  <div class="grid gap-6 lg:grid-cols-3">
    {#each lanes as lane (lane.key)}
      <section
        class="rounded-xl bg-dark-blue/60 outline-1 outline-gold/50 backdrop-blur-sm"
        aria-labelledby="lane-{lane.key}"
      >
        <header class="flex items-center gap-3 border-b border-gold/25 px-5 py-4">
          <span class="size-2.5 rotate-45 rounded-[2px] {lane.dot}" aria-hidden="true"></span>
          <div class="min-w-0 flex-1">
            <h2 id="lane-{lane.key}" class="font-lora text-xl font-bold text-parchment">
              {lane.title}
            </h2>
            <p class="font-lora text-sm text-sky-ice/60 italic">{lane.note}</p>
          </div>
          <span class="rounded-full bg-gold px-2.5 font-lora text-sm font-bold text-dark-blue"
            >{byLane[lane.key].length}</span
          >
        </header>

        {#if byLane[lane.key].length}
          <ul class="divide-y divide-gold/15">
            {#each byLane[lane.key] as order (order.id)}
              <li class="px-5 py-4">
                <div class="flex items-center gap-4">
                  <Link href={shopItem(order.item.id)} class="grid size-14 shrink-0 place-items-center">
                    <ItemImage item={order.item} class="max-h-14 max-w-14" />
                  </Link>
                  <div class="min-w-0 flex-1">
                    <p class="truncate font-lora text-lg font-bold text-cream">
                      {order.quantity > 1 ? `${order.quantity}× ` : ''}{order.item.name}
                    </p>
                    <p class="font-lora text-sm text-sky-ice/60 italic">
                      {order.total} XP · {formatDate(order.sent_at ?? order.closed_at ?? order.created_at)}
                      {#if order.status === 'dropped'}· dropped, you didn't qualify{/if}
                    </p>
                  </div>
                </div>

                {#if order.status === 'sent' && order.staff_note}
                  <p
                    class="mt-3 rounded-sm border-l-2 border-gold/60 bg-white/5 px-3 py-2 font-lora text-sm whitespace-pre-line text-pale-blue italic"
                  >
                    {order.staff_note}
                  </p>
                {/if}

                {#if order.status === 'pending'}
                  {#if order.cancel_requested}
                    <p class="mt-3 font-lora text-sm text-parchment italic">Cancellation requested</p>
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
                          class="h-9 cursor-pointer rounded-full bg-gold px-4 font-lora text-sm font-bold text-dark-blue disabled:cursor-not-allowed disabled:opacity-50"
                        >
                          Ask staff
                        </button>
                        <button
                          type="button"
                          class="h-9 cursor-pointer rounded-full px-4 font-lora text-sm text-cream/80 hover:text-cream"
                          onclick={() => (asking = null)}
                        >
                          Never mind
                        </button>
                      </div>
                    </form>
                  {:else}
                    <button
                      type="button"
                      class="mt-2 cursor-pointer font-lora text-sm text-sky-ice/60 italic underline decoration-gold/50 decoration-dotted underline-offset-4 hover:text-cream"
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
            class="m-5 rounded-sm border border-dashed border-gold/25 py-6 text-center font-lora text-sm text-sky-ice/50 italic"
          >
            Nothing here
          </p>
        {/if}
      </section>
    {/each}
  </div>
{:else}
  <section class="rounded-xl bg-dark-blue/60 px-6 py-16 text-center outline-1 outline-gold/50">
    <p class="font-lora text-3xl font-bold text-parchment">No orders yet</p>
    <p class="mt-2 font-lora text-pale-blue italic">That XP won't spend itself.</p>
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

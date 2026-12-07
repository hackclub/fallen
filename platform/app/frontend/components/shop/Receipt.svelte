<script lang="ts">
  import { router } from '@inertiajs/svelte'
  import HoldButton from '@/components/HoldButton.svelte'
  import ItemImage from './ItemImage.svelte'
  import { MAX_QUANTITY, refusal, type Wallet } from './wallet'
  import { shopItem, shopItemOrders, signIn } from '@/routes'
  import type { ShopItem } from '@/types'

  // One item as a till receipt, in the shop's popup: how many, what it costs against their balance, and a hold
  // button to order once nothing is in the way. `ordered` is how many they already have. An item with options
  // (which nights, which size) is bought by ticking them instead, one each; `booked` are the ones they already have.
  let {
    item,
    wallet,
    ordered,
    booked,
    addressShared,
    titleId,
    onClose,
  }: {
    item: ShopItem
    wallet: Wallet | null
    ordered: number
    booked: string[]
    addressShared: boolean
    titleId: string
    onClose: () => void
  } = $props()

  // Signing in again with `address` asks Hack Club Auth for it, then comes back to this item.
  const addressUrl = $derived(signIn({ query: { address: 1, return_to: shopItem(item.id).url } }).url)

  const isEvent = $derived(item.category === 'event')
  // The most they can take: stock, what's left of the per-person limit, and ShopOrder::MAX_QUANTITY.
  const most = $derived(
    Math.max(
      0,
      Math.min(
        MAX_QUANTITY,
        item.stock ?? MAX_QUANTITY,
        item.per_person_limit === null ? MAX_QUANTITY : item.per_person_limit - ordered,
      ),
    ),
  )

  const hasOptions = $derived(item.options.length > 0)
  let picked = $state<string[]>([])
  let counted = $state(1)
  const quantity = $derived(hasOptions ? picked.length : counted)
  let flights = $state(false)
  let sending = $state(false)
  // Bumped after a refused order so the hold button can be held again.
  let attempt = $state(0)

  $effect(() => {
    if (counted > most) counted = Math.max(1, most)
  })

  function toggle(option: string) {
    picked = picked.includes(option) ? picked.filter((o) => o !== option) : [...picked, option]
  }

  const total = $derived(item.price * quantity)
  const left = $derived(wallet ? wallet.balance - total : 0)

  // What stands in the way, in the order the server checks it.
  const blocker = $derived.by((): { label: string; href?: string } | null => {
    if (!wallet) return { label: 'Sign in to buy', href: signIn().url }
    if (item.stock === 0) return { label: 'Sold out' }
    if (most === 0) return { label: `You have the most you can get (${item.per_person_limit})` }
    if (hasOptions && quantity === 0) return { label: 'Pick one' }
    if (quantity > most) return { label: `You can pick ${most} more` }
    const why = refusal(item, wallet, quantity, flights)
    if (why) return { label: why }
    if (item.ships && !addressShared) return { label: 'Share your address', href: addressUrl }
    return null
  })

  function order() {
    sending = true
    router.post(
      shopItemOrders(item.id),
      { quantity, flights, options: picked },
      {
        onFinish: () => {
          sending = false
          attempt++
        },
      },
    )
  }
</script>

<div class="w-full max-w-lg">
  <div class="receipt relative font-outfit text-ink">
    <button
      type="button"
      onclick={onClose}
      class="absolute -top-10 left-0 cursor-pointer rounded-t-2xl bg-paper px-4 pt-2 pb-3 font-montserrat text-sm font-semibold text-ink-soft hover:text-ink"
    >
      ‹ Shop
    </button>

    <div class="paper-body rounded-tr-[30px] bg-paper px-6 pt-4 pb-8 md:px-8">
      <div class="-mt-24 flex h-44 justify-center">
        <ItemImage {item} eager class="h-full max-w-[75%]" />
      </div>

      <h2 id={titleId} class="mt-4 text-center font-display text-3xl">{item.name}</h2>
      {#if item.description}
        <p class="mt-2 text-center whitespace-pre-line text-ink-soft">{item.description}</p>
      {/if}

      {#if item.stock !== null || item.per_person_limit !== null}
        <p class="mt-3 text-center font-montserrat text-xs font-semibold text-ink-soft">
          {[
            item.stock !== null && `${item.stock} left`,
            item.per_person_limit !== null &&
              `up to ${item.per_person_limit} each${ordered ? ` (you have ${ordered})` : ''}`,
          ]
            .filter(Boolean)
            .join(' · ')}
        </p>
      {/if}

      {#if isEvent}
        <p class="mt-4 rounded-2xl bg-parchment/60 px-4 py-3 text-sm">
          For the trip. Only for people who have booked their flight or are confident they'll come, and have
          more than {wallet?.event_min_approved_xp ?? 300} approved XP. If you don't qualify, it's dropped and costs
          nothing.
        </p>
      {/if}

      <hr class="my-6 border-t-2 border-dashed border-paper-edge" />

      {#if hasOptions}
        <div class="flex flex-wrap justify-center gap-2" role="group" aria-label="Options">
          {#each item.options as option (option)}
            {@const have = booked.includes(option)}
            <button
              type="button"
              aria-pressed={have || picked.includes(option)}
              disabled={have}
              class={[
                'game-btn min-h-0 rounded-full px-4 py-2 text-base',
                have || picked.includes(option) ? 'game-btn-blue' : 'game-btn-white',
              ]}
              onclick={() => toggle(option)}
            >
              {option}{have ? ' ✓' : ''}
            </button>
          {/each}
        </div>
        <div class="mt-4 flex items-center justify-between gap-4">
          <span class="text-sm text-ink-soft tabular-nums">
            {quantity} × {item.price} XP
          </span>
          <span class="font-display text-2xl tabular-nums">{total} XP</span>
        </div>
      {:else}
        <div class="flex items-center justify-between gap-4">
          <div class="flex items-center gap-2">
            <button
              type="button"
              class="game-btn game-btn-white size-10 min-h-0 rounded-full p-0 text-xl"
              aria-label="One fewer"
              disabled={counted <= 1}
              onclick={() => counted--}>−</button
            >
            <span class="w-8 text-center font-display text-2xl tabular-nums" aria-live="polite"
              >{counted}</span
            >
            <button
              type="button"
              class="game-btn game-btn-white size-10 min-h-0 rounded-full p-0 text-xl"
              aria-label="One more"
              disabled={counted >= most}
              onclick={() => counted++}>+</button
            >
            <span class="ml-2 text-sm text-ink-soft tabular-nums">× {item.price} XP</span>
          </div>
          <span class="font-display text-2xl tabular-nums">{total} XP</span>
        </div>
      {/if}

      {#if wallet}
        <hr class="my-6 border-t-2 border-dashed border-paper-edge" />
        {#if wallet.to_go > 0}
          <!-- Before qualifying there's no balance yet, only what's already promised out of it. -->
          <dl class="space-y-2 text-sm tabular-nums">
            <div class="flex justify-between">
              <dt class="text-ink-soft">Until you reach {wallet.qualifying_xp}</dt>
              <dd>{wallet.to_go} XP</dd>
            </div>
            {#if wallet.spent > 0}
              <div class="flex justify-between">
                <dt class="text-ink-soft">Already spent</dt>
                <dd>{wallet.spent} XP</dd>
              </div>
            {/if}
            <div class="flex justify-between">
              <dt class="text-ink-soft">This order</dt>
              <dd>{total} XP</dd>
            </div>
          </dl>
          {#if isEvent}
            <p class="mt-3 text-sm text-ink-soft">
              It comes out of your first {wallet.spent + wallet.funding + total} XP past {wallet.qualifying_xp}.
            </p>
          {/if}
        {:else}
          <dl class="space-y-2 text-sm tabular-nums">
            <div class="flex justify-between">
              <dt class="text-ink-soft">Your balance</dt>
              <dd>{wallet.balance} XP</dd>
            </div>
            <div class="flex justify-between">
              <dt class="text-ink-soft">This order</dt>
              <dd>−{total} XP</dd>
            </div>
            <div class="flex items-end justify-between pt-2">
              <dt class="font-montserrat font-semibold">Left over</dt>
              <dd class={['font-display text-3xl', left < 0 && !isEvent && 'text-hc-red']}>{left} XP</dd>
            </div>
          </dl>
          {#if isEvent && left < 0}
            <p class="mt-2 text-sm text-ink-soft">
              The rest comes out of the XP you make from here, so your balance starts lower.
            </p>
          {/if}
        {/if}
      {/if}

      {#if wallet && isEvent && wallet.event_unlocked}
        <label
          class="mt-6 flex cursor-pointer items-start gap-3 rounded-2xl border-2 border-paper-rim bg-[#fffdf8] p-4"
        >
          <input type="checkbox" bind:checked={flights} class="mt-1 size-5 accent-[#1cb0f6]" />
          <span>
            <span class="font-montserrat font-semibold"
              >I have booked my flight/am confident that I'll come to the event</span
            >
            <span class="mt-1 block text-sm text-ink-soft">
              Trip items can't be refunded, so only tick this if you're sure.
            </span>
          </span>
        </label>
      {/if}

      {#if item.ships && wallet}
        <p class="mt-6 text-sm text-ink-soft">
          {addressShared
            ? 'We post it to your address on Hack Club Auth.'
            : 'We post it to you, so we need your address from Hack Club Auth.'}
        </p>
      {/if}

      <div class="mt-6 flex flex-col items-center gap-2">
        {#if blocker?.href}
          <a href={blocker.href} class="game-btn game-btn-blue w-full">{blocker.label}</a>
        {:else if blocker}
          <button type="button" class="game-btn w-full" disabled>{blocker.label}</button>
        {:else}
          {#key attempt}
            <div class="w-full [&>button]:w-full">
              <HoldButton
                game
                label="Hold to order for {total} XP"
                holding={sending ? 'Ordering...' : 'Keep holding'}
                done="Ordering..."
                seconds={1.2}
                onconfirm={order}
              />
            </div>
          {/key}
        {/if}
        <p class="text-xs text-ink-soft">
          Orders are final. Staff can cancel one if you ask before it's sent.
        </p>
      </div>
    </div>
    <div class="torn h-4" aria-hidden="true"></div>
  </div>
</div>

<style>
  .receipt {
    filter: drop-shadow(0 30px 40px rgb(0 0 0 / 0.45));
  }
  /* A torn bottom edge: scallops of the paper's colour, repeated whole so none is cut at the ends. */
  .torn {
    background-image: radial-gradient(circle at 50% 0, var(--color-paper) 0.6rem, transparent 0.65rem);
    background-size: 1.25rem 1rem;
    background-repeat: round no-repeat;
  }
</style>

<script lang="ts" module>
  export { default as layout } from '@/layouts/SkyLayout.svelte'
</script>

<script lang="ts">
  import { router } from '@inertiajs/svelte'
  import { prefersReducedMotion } from 'svelte/motion'
  import { starPath } from '@/components/GoldFrame.svelte'
  import Link from '@/components/Link.svelte'
  import PageTitle from '@/components/PageTitle.svelte'
  import ItemImage from '@/components/shop/ItemImage.svelte'
  import ItemTile from '@/components/shop/ItemTile.svelte'
  import PriceTag from '@/components/shop/PriceTag.svelte'
  import Receipt from '@/components/shop/Receipt.svelte'
  import StandingChip from '@/components/shop/StandingChip.svelte'
  import WalletLine from '@/components/shop/WalletLine.svelte'
  import type { Wallet } from '@/components/shop/wallet'
  import { shop, shopItem, shopOrders } from '@/routes'
  import type { ShopItem } from '@/types'

  let {
    items,
    wallet,
    open,
    ordered,
    booked,
    address_shared,
  }: {
    items: ShopItem[]
    wallet: Wallet | null
    // The item whose popup is open (/shop/items/:id), and how many of each they already have, by id.
    open: string | null
    ordered: Record<string, number>
    // Options they already have of each item with options, by id.
    booked: Record<string, string[]>
    address_shared: boolean
  } = $props()

  const trip = $derived(items.filter((i) => i.category !== 'general'))
  const gear = $derived(items.filter((i) => i.category === 'general'))
  const opened = $derived(open ? items.find((i) => i.id === open) : undefined)

  // The popup opens and closes on this page, with no request: only the URL changes, so the link still works and
  // Back closes it.
  function show(event: MouseEvent, id: string | null) {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.button !== 0) return
    event.preventDefault()
    router.push({
      url: id ? shopItem(id).url : shop.show().url,
      props: (props) => ({ ...props, open: id }),
      preserveScroll: true,
      preserveState: true,
    })
  }
  // Out of the page's stacking context, so the dim covers the pet and its timer too.
  function toBody(node: HTMLElement) {
    document.body.append(node)
    return () => node.remove()
  }

  const close = () =>
    router.push({
      url: shop.show().url,
      props: (props) => ({ ...props, open: null }),
      preserveScroll: true,
      preserveState: true,
    })

  // The hero cycles through what admins featured. With none, it holds up the priciest thing they can't get yet, as
  // something to aim for.
  const spotlight = $derived.by(() => {
    const open = items.filter((i) => i.stock !== 0 && i.category !== 'event')
    const out = wallet ? open.filter((i) => i.price > wallet.balance) : open
    return out.reduce<ShopItem | null>((best, i) => (!best || i.price > best.price ? i : best), null)
  })
  const featured = $derived(items.filter((i) => i.featured))
  const slides = $derived(featured.length ? featured : spotlight ? [spotlight] : [])

  let index = $state(0)
  let direction = $state(1)
  let paused = $state(false)
  let offscreen = $state(false)
  const slide = $derived(slides[index % Math.max(slides.length, 1)])

  function go(step: number) {
    direction = step
    index = (index + step + slides.length) % slides.length
  }

  // Moves on every 7 seconds while nobody is looking at it closely.
  $effect(() => {
    if (slides.length < 2 || paused || offscreen || prefersReducedMotion.current) return
    const timer = setInterval(() => go(1), 7000)
    return () => clearInterval(timer)
  })

  function watchVisibility(el: HTMLElement) {
    const observer = new IntersectionObserver(([entry]) => (offscreen = !entry.isIntersecting))
    observer.observe(el)
    return () => observer.disconnect()
  }

  // Swipe on phones.
  let touchX = 0
</script>

<svelte:head><title>Shop · Fallen</title></svelte:head>

<PageTitle title="Shop" subtitle="Spend what you make past qualifying.">
  {#if wallet}
    <Link
      href={shopOrders.index()}
      class="inline-flex h-11 items-center rounded-full border border-white/25 bg-white/10 px-5 font-montserrat font-semibold text-cream outline-offset-4 outline-cream hover:bg-white/15 focus-visible:outline-2"
    >
      Your orders
    </Link>
  {/if}
</PageTitle>

{#if wallet}
  <section class="glass mb-8 px-5 py-5 md:px-6" aria-label="Your balance">
    <WalletLine {wallet} />
  </section>
{/if}

{#if trip.length}
  <!-- Extras for the trip come first: people saving for the event are the ones who most need to find them. -->
  <section class="mb-16" aria-labelledby="shop-trip">
    <div class="flex flex-wrap items-end justify-between gap-x-10 gap-y-4">
      <div class="max-w-xl">
        <h2 id="shop-trip" class="flex items-center gap-3 font-display text-4xl text-white">
          <svg viewBox="0 0 29.1 29.1" class="size-5 rotate-45 text-saffron" aria-hidden="true">
            <path d={starPath} fill="currentColor" />
          </svg>
          For the trip
        </h2>
        <p class="mt-2 text-pale-blue">
          {#if wallet && !wallet.to_go && wallet.balance > 0}
            Extra nights and rides at the event, and money toward getting there.
          {:else}
            THESE CAN BE BOOKED EVEN IF YOU HAVE 0 BALANCE! You'll just need to earn them back after the event
            to make your balance not negative.
          {/if}
        </p>
      </div>
      {#if wallet}
        {#if wallet.event_unlocked}
          <p class="chip bg-mint text-dark-purple">
            <span aria-hidden="true">✓</span> You can book event extras
          </p>
        {:else}
          <div class="w-full max-w-64 text-sm">
            <p class="flex justify-between font-montserrat font-semibold text-cream">
              <span>XP from approved projects</span>
              <span class="tabular-nums">{wallet.approved_xp} / {wallet.event_min_approved_xp}</span>
            </p>
            <div class="meter mt-2">
              <div
                style:width="{Math.min(wallet.approved_xp / wallet.event_min_approved_xp, 1) * 100}%"
              ></div>
            </div>
            <p class="mt-1.5 text-pale-blue">
              Past {wallet.event_min_approved_xp}, you can book event extras
            </p>
          </div>
        {/if}
      {/if}
    </div>
    <ul class="grid gap-x-6 gap-y-16 pt-14 sm:grid-cols-2 lg:grid-cols-3">
      {#each trip as item (item.id)}
        <li><ItemTile {item} {wallet} onopen={(e) => show(e, item.id)} /></li>
      {/each}
    </ul>
  </section>
{/if}

{#if slide}
  <!-- Like How It Works on the landing page: the item floats on the sky with a soft light behind it and its shadow
       under it, the words beside it, and no box. -->
  <section
    class="relative mb-14 grid items-center gap-x-12 gap-y-2 md:grid-cols-2"
    aria-roledescription="carousel"
    aria-label={featured.length ? 'Featured' : 'Worth saving for'}
    onmouseenter={() => (paused = true)}
    onmouseleave={() => (paused = false)}
    onfocusin={() => (paused = true)}
    onfocusout={() => (paused = false)}
    ontouchstart={(e) => (touchX = e.touches[0].clientX)}
    ontouchend={(e) => {
      const dx = e.changedTouches[0].clientX - touchX
      if (slides.length > 1 && Math.abs(dx) > 40) go(dx < 0 ? 1 : -1)
    }}
    {@attach watchVisibility}
  >
    {#key slide.id}
      <div class="hero-text order-2" style:--from="{direction * 24}px">
        <p class="flex items-center gap-2 font-lora text-lg text-saffron italic">
          <svg viewBox="0 0 29.1 29.1" class="size-4 rotate-45 text-saffron" aria-hidden="true">
            <path d={starPath} fill="currentColor" />
          </svg>
          {featured.length ? 'Featured' : 'Worth saving for'}
        </p>
        <h2 class="mt-2 font-lora text-5xl font-bold text-white md:text-6xl">{slide.name}</h2>
        {#if slide.description}
          <p class="mt-3 line-clamp-3 max-w-md text-lg text-pale-blue">{slide.description}</p>
        {/if}
        <div class="mt-5 flex flex-wrap items-center gap-3">
          <PriceTag price={slide.price} class="text-lg" />
          <StandingChip item={slide} {wallet} />
        </div>
        <a
          href={shopItem(slide.id).url}
          class="pill-glass mt-7 inline-flex"
          aria-label="See {slide.name}"
          onclick={(e) => show(e, slide.id)}
        >
          Take a look
        </a>
        {#if slides.length > 1}
          <div class="mt-8 flex items-center gap-2">
            {#each slides as s, i (s.id)}
              <button
                type="button"
                class="grid size-6 cursor-pointer place-items-center"
                aria-label="Show {s.name}"
                aria-current={i === index}
                onclick={() => {
                  direction = i > index ? 1 : -1
                  index = i
                }}
              >
                <svg
                  viewBox="0 0 29.1 29.1"
                  class={[
                    'rotate-45 transition-[width,height,color] duration-300',
                    i === index ? 'size-4 text-saffron' : 'size-2.5 text-white/30 hover:text-white/60',
                  ]}
                  aria-hidden="true"
                >
                  <path d={starPath} fill="currentColor" />
                </svg>
              </button>
            {/each}
          </div>
        {/if}
      </div>

      <div
        class="hero-art relative order-1 mx-auto aspect-square w-full max-w-64 md:mr-0 md:max-w-80"
        style:--from="{direction * 40}px"
      >
        <div
          class="absolute inset-0 rounded-full scale-125 bg-[radial-gradient(circle,rgb(140_160_255/0.7),rgb(81_100_211/0.4)_35%,transparent_68%)] blur-md"
          aria-hidden="true"
        ></div>
        <div
          class="absolute bottom-[12%] left-1/2 h-[8%] w-[55%] -translate-x-1/2 rounded-[50%] bg-black/50 blur-lg"
          aria-hidden="true"
        ></div>
        <div class="float absolute inset-[16%] bottom-[20%] grid place-items-center">
          <ItemImage item={slide} class="size-full" />
        </div>
      </div>
    {/key}
  </section>
{/if}

{#if gear.length}
  {#if trip.length}<h2 class="mb-2 font-display text-4xl text-white">Everything else</h2>{/if}
  <ul class="grid gap-x-6 gap-y-16 pt-10 sm:grid-cols-2 lg:grid-cols-3">
    {#each gear as item, i (item.id)}
      <li>
        <ItemTile
          {item}
          {wallet}
          onopen={(e) => show(e, item.id)}
          class={i % 3 === 1 ? 'bg-white/[0.13]' : ''}
        />
      </li>
    {/each}
  </ul>
{/if}
{#if !items.length}
  <section class="glass px-6 py-16 text-center">
    <p class="font-display text-3xl text-white">Nothing here yet</p>
    <p class="mt-2 text-pale-blue">Check back soon.</p>
  </section>
{/if}

<svelte:window onkeydown={(e) => opened && e.key === 'Escape' && close()} />

{#if opened}
  <div
    {@attach toBody}
    class="popup-backdrop fixed inset-0 z-[90] overflow-y-auto overscroll-contain px-4 pt-32 pb-10"
    role="dialog"
    aria-modal="true"
    aria-labelledby="shop-item-title"
  >
    <button type="button" class="fixed inset-0 cursor-default" aria-label="Close" onclick={close}></button>
    <div class="popup-card relative mx-auto max-w-lg">
      {#key opened.id}
        <Receipt
          item={opened}
          {wallet}
          ordered={ordered[opened.id] ?? 0}
          booked={booked[opened.id] ?? []}
          addressShared={address_shared}
          titleId="shop-item-title"
          onClose={close}
        />
      {/key}
    </div>
  </div>
{/if}

<style>
  .hero-text,
  .hero-art {
    animation: hero-in 0.5s cubic-bezier(0.22, 1, 0.36, 1) both;
  }
  .hero-art {
    animation-name: hero-art-in;
    animation-timing-function: cubic-bezier(0.34, 1.56, 0.64, 1);
  }
  .float {
    animation: float 6s ease-in-out infinite;
  }
  @keyframes float {
    50% {
      translate: 0 -10px;
    }
  }
  @keyframes hero-in {
    from {
      opacity: 0;
      translate: var(--from) 0;
    }
  }
  @keyframes hero-art-in {
    from {
      opacity: 0;
      scale: 0.85;
      rotate: 6deg;
    }
  }
  /* the shop dims behind the receipt, which pops up from below */
  .popup-backdrop {
    background: rgb(6 9 30 / 0.72);
    animation: popup-fade 0.2s ease-out both;
  }
  .popup-card {
    animation: popup-pop 0.42s cubic-bezier(0.34, 1.56, 0.64, 1) both;
  }
  :global(html:has(.popup-backdrop)) {
    overflow: hidden;
  }
  @keyframes popup-fade {
    from {
      opacity: 0;
    }
  }
  @keyframes popup-pop {
    from {
      opacity: 0;
      transform: translateY(24px) scale(0.92);
    }
  }
  @media (prefers-reduced-motion: reduce) {
    .popup-backdrop,
    .popup-card,
    .hero-text,
    .hero-art,
    .float {
      animation: none;
    }
  }
</style>

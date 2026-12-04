<script lang="ts" module>
  export { default as layout } from '@/layouts/SkyLayout.svelte'
</script>

<script lang="ts">
  import { prefersReducedMotion } from 'svelte/motion'
  import Link from '@/components/Link.svelte'
  import PageTitle from '@/components/PageTitle.svelte'
  import ItemImage from '@/components/shop/ItemImage.svelte'
  import PriceTag from '@/components/shop/PriceTag.svelte'
  import StandingChip from '@/components/shop/StandingChip.svelte'
  import WalletLine from '@/components/shop/WalletLine.svelte'
  import type { Wallet } from '@/components/shop/wallet'
  import { shopItem, shopOrders } from '@/routes'
  import type { ShopItem } from '@/types'

  let { items, wallet }: { items: ShopItem[]; wallet: Wallet | null } = $props()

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

{#if slide}
  <section
    class="glass relative mb-12 overflow-hidden"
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
    <div class="grid items-center gap-6 md:grid-cols-[1fr_minmax(0,22rem)]">
      {#key slide.id}
        <div class="hero-text order-2 px-5 pb-6 md:order-1 md:py-8 md:pl-8" style:--from="{direction * 24}px">
          <span class="chip">{featured.length ? 'Featured' : 'Worth saving for'}</span>
          <h2 class="mt-3 font-display text-4xl text-white md:text-5xl">{slide.name}</h2>
          {#if slide.description}
            <p class="mt-2 line-clamp-3 max-w-prose text-pale-blue">{slide.description}</p>
          {/if}
          <div class="mt-4 flex flex-wrap items-center gap-3">
            <PriceTag price={slide.price} class="text-lg" />
            <StandingChip item={slide} {wallet} />
          </div>
          <Link
            href={shopItem(slide.id)}
            class="game-btn game-btn-blue mt-6 min-w-40"
            aria-label="See {slide.name}"
          >
            Take a look
          </Link>
        </div>
        <div
          class="hero-art relative order-1 grid aspect-square place-items-center bg-[radial-gradient(circle_at_50%_45%,var(--color-bright-blue),var(--color-blue)_55%,transparent_75%)] md:order-2"
          style:--from="{direction * 40}px"
        >
          <ItemImage item={slide} class="size-[72%]" />
        </div>
      {/key}
    </div>

    {#if slides.length > 1}
      <div class="absolute right-4 bottom-4 flex items-center gap-2">
        {#each slides as s, i (s.id)}
          <button
            type="button"
            class={[
              'h-2 cursor-pointer rounded-full transition-[width,background-color] duration-300',
              i === index ? 'w-6 bg-cream' : 'w-2 bg-white/30 hover:bg-white/50',
            ]}
            aria-label="Show {s.name}"
            aria-current={i === index}
            onclick={() => {
              direction = i > index ? 1 : -1
              index = i
            }}
          ></button>
        {/each}
        <button
          type="button"
          class="ml-2 grid size-9 cursor-pointer place-items-center rounded-full bg-white/10 text-cream hover:bg-white/20"
          aria-label="Previous"
          onclick={() => go(-1)}
        >
          ‹
        </button>
        <button
          type="button"
          class="grid size-9 cursor-pointer place-items-center rounded-full bg-white/10 text-cream hover:bg-white/20"
          aria-label="Next"
          onclick={() => go(1)}
        >
          ›
        </button>
      </div>
    {/if}
  </section>
{/if}

{#if items.length}
  <ul class="grid gap-x-6 gap-y-16 pt-10 sm:grid-cols-2 lg:grid-cols-3">
    {#each items as item, i (item.id)}
      <li>
        <Link
          href={shopItem(item.id)}
          class={[
            'tile group flex h-full flex-col px-5 pb-4',
            i % 3 === 1 && 'bg-white/[0.13]',
            item.stock === 0 && 'opacity-80',
          ]}
        >
          <div class="-mt-12 flex h-40 justify-center">
            <ItemImage
              {item}
              class="h-full max-w-[80%] transition-transform duration-300 ease-[cubic-bezier(0.34,1.56,0.64,1)] group-hover:-translate-y-1 group-hover:-rotate-3 motion-reduce:transition-none"
            />
          </div>
          <h3 class="mt-4 font-montserrat text-xl font-semibold tracking-[-0.02em] text-white">
            {item.name}
          </h3>
          {#if item.description}
            <p class="mt-1 line-clamp-2 text-sm text-pale-blue">{item.description}</p>
          {/if}
          <div class="mt-2 flex flex-wrap gap-2">
            {#if item.category === 'event'}<span class="chip">For the trip</span>{/if}
            {#if item.stock !== null && item.stock > 0}<span class="chip">{item.stock} left</span>{/if}
          </div>
          <div
            class="mt-auto flex flex-wrap items-center justify-between gap-2 border-t border-white/10 pt-3"
          >
            <PriceTag price={item.price} />
            <StandingChip {item} {wallet} />
          </div>
        </Link>
      </li>
    {/each}
  </ul>
{:else}
  <section class="glass px-6 py-16 text-center">
    <p class="font-display text-3xl text-white">Nothing here yet</p>
    <p class="mt-2 text-pale-blue">Check back soon.</p>
  </section>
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
  @media (prefers-reduced-motion: reduce) {
    .hero-text,
    .hero-art {
      animation: none;
    }
  }
</style>

<script lang="ts" module>
  export { default as layout } from '@/layouts/SkyLayout.svelte'
</script>

<script lang="ts">
  import { prefersReducedMotion } from 'svelte/motion'
  import Link from '@/components/Link.svelte'
  import GoldFrame from '@/components/GoldFrame.svelte'
  import HoloShine from '@/components/HoloShine.svelte'
  import PageTitle from '@/components/PageTitle.svelte'
  import Ornament from '@/components/shop/Ornament.svelte'
  import ItemImage from '@/components/shop/ItemImage.svelte'
  import PriceTag from '@/components/shop/PriceTag.svelte'
  import StandingChip from '@/components/shop/StandingChip.svelte'
  import WalletLine from '@/components/shop/WalletLine.svelte'
  import type { Wallet } from '@/components/shop/wallet'
  import { shopItem, shopOrders } from '@/routes'
  import type { ShopItem } from '@/types'
  import { holo } from '@/lib/holo'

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

{#snippet diamond(cls = '')}
  <span class="size-2 shrink-0 rotate-45 rounded-xs bg-gold {cls}" aria-hidden="true"></span>
{/snippet}

<PageTitle title="Shop" subtitle="Spend what you make past qualifying.">
  {#if wallet}
    <Link
      href={shopOrders.index()}
      class="inline-flex h-11 items-center gap-2 rounded-full border border-gold/60 bg-dark-blue/50 px-5 font-lora font-semibold text-parchment outline-offset-4 outline-gold backdrop-blur-sm transition-colors hover:border-gold hover:bg-dark-blue/70 focus-visible:outline-2"
    >
      {@render diamond('size-1.5')} Your orders
    </Link>
  {/if}
</PageTitle>

{#if wallet}
  <section
    class="relative mb-10 rounded-xl bg-dark-blue/60 px-6 py-5 outline-1 outline-gold/50 backdrop-blur-sm md:px-8"
    aria-label="Your balance"
  >
    <WalletLine {wallet} />
  </section>
{/if}

{#if slide}
  <section
    class="relative mb-16 overflow-hidden rounded-xl bg-[radial-gradient(ellipse_at_75%_50%,rgb(81_100_211/0.55),transparent_60%),linear-gradient(160deg,var(--color-indigo),var(--color-dark-blue))]"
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
    <GoldFrame />
    <div
      class="relative z-4 grid items-center gap-4 px-8 py-10 md:grid-cols-[1fr_minmax(0,24rem)] md:px-14 md:py-14"
    >
      {#key slide.id}
        <div class="hero-text order-2 text-center md:order-1 md:text-left" style:--from="{direction * 24}px">
          <p
            class="flex items-center justify-center gap-3 font-lora text-sm tracking-[0.25em] text-saffron uppercase md:justify-start"
          >
            {@render diamond('size-1.5')}
            {featured.length ? 'Featured' : 'Worth saving for'}
            {@render diamond('size-1.5')}
          </p>
          <h2
            class="mt-3 font-lora text-5xl font-bold text-parchment text-shadow-md text-shadow-dark-purple/50 md:text-6xl"
          >
            {slide.name}
          </h2>
          {#if slide.description}
            <p class="mt-3 line-clamp-3 max-w-prose font-lora text-lg text-pale-blue italic">
              {slide.description}
            </p>
          {/if}
          <div class="mt-5 flex flex-wrap items-center justify-center gap-4 md:justify-start">
            <PriceTag price={slide.price} class="px-4 py-1 text-xl" />
            <StandingChip item={slide} {wallet} />
          </div>
          <Link
            href={shopItem(slide.id)}
            class="group mt-7 inline-flex items-center gap-3 font-lora text-2xl font-bold tracking-wide text-cream uppercase transition-colors hover:text-mint"
            aria-label="See {slide.name}"
          >
            <Ornament class="h-auto w-16 text-gold transition-transform group-hover:-translate-x-1 md:w-24" />
            Take a look
            <Ornament
              flip
              class="h-auto w-16 text-gold transition-transform group-hover:translate-x-1 md:w-24"
            />
          </Link>
        </div>
        <div
          class="hero-art relative order-1 grid aspect-square place-items-center md:order-2"
          style:--from="{direction * 40}px"
        >
          <!-- lit from behind, like the companions' portraits, with a gold ring round the light -->
          <div
            class="absolute inset-[8%] rounded-full bg-[radial-gradient(circle_at_50%_45%,var(--color-bright-blue),var(--color-blue)_55%,transparent_72%)]"
          ></div>
          <div class="absolute inset-[14%] rounded-full border border-gold/40"></div>
          <div class="absolute inset-[18%] rounded-full border border-gold/15"></div>
          <ItemImage item={slide} class="relative size-[68%]" />
        </div>
      {/key}
    </div>

    {#if slides.length > 1}
      <div
        class="absolute inset-x-0 bottom-6 z-4 flex items-center justify-center gap-3 md:right-12 md:left-auto"
      >
        <button
          type="button"
          class="grid size-8 cursor-pointer place-items-center rounded-full border border-gold/60 font-lora text-gold transition-colors hover:bg-gold hover:text-dark-blue"
          aria-label="Previous"
          onclick={() => go(-1)}
        >
          ‹
        </button>
        {#each slides as s, i (s.id)}
          <button
            type="button"
            class={[
              'size-2.5 rotate-45 cursor-pointer rounded-[2px] border border-gold transition-colors duration-300',
              i === index ? 'bg-gold' : 'bg-transparent hover:bg-gold/40',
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
          class="grid size-8 cursor-pointer place-items-center rounded-full border border-gold/60 font-lora text-gold transition-colors hover:bg-gold hover:text-dark-blue"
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
  <ul class="grid gap-6 sm:grid-cols-2 lg:grid-cols-3">
    {#each items as item (item.id)}
      <li>
        <Link
          href={shopItem(item.id)}
          class={[
            'holo-card relative flex h-full flex-col rounded-xl bg-dark-blue/70 p-3 outline-2 outline-gold backdrop-blur-sm',
            item.stock === 0 && 'opacity-75 outline-gold/50',
          ]}
          {@attach (el: HTMLElement) => holo(el, { maxTilt: 8 }).destroy}
        >
          <!-- the item on the sky's bright blue, lit from behind, its price on a gold tag -->
          <div
            class="relative grid aspect-4/3 place-items-center overflow-hidden rounded-lg bg-[radial-gradient(circle_at_50%_42%,var(--color-bright-blue),var(--color-blue)_50%,var(--color-dark-blue))]"
          >
            <ItemImage {item} class="size-[72%]" />
            <PriceTag price={item.price} class="absolute top-3 right-3 text-sm" />
            {#if item.category === 'event'}
              <span
                class="absolute top-3 left-3 rounded-full bg-dark-blue/70 px-3 py-0.5 font-lora text-xs text-parchment italic"
                >For the trip</span
              >
            {/if}
          </div>
          <div class="flex flex-1 flex-col items-center px-2 pt-4 pb-2 text-center">
            <h3 class="flex items-center gap-3 font-lora text-2xl font-bold text-cream">
              {@render diamond()}
              {item.name}
              {@render diamond()}
            </h3>
            {#if item.description}
              <p class="mt-1 line-clamp-2 font-lora text-sm text-pale-blue italic">{item.description}</p>
            {/if}
            <div class="mt-auto flex flex-wrap items-center justify-center gap-x-4 gap-y-1 pt-3">
              <StandingChip {item} {wallet} />
              {#if item.stock !== null && item.stock > 0}
                <span class="font-lora text-sm text-sky-ice/60 italic">{item.stock} left</span>
              {/if}
            </div>
          </div>
          <HoloShine />
        </Link>
      </li>
    {/each}
  </ul>
{:else}
  <section class="relative rounded-xl bg-dark-blue/60 px-6 py-16 text-center outline-1 outline-gold/50">
    <p class="font-lora text-3xl font-bold text-parchment">Nothing here yet</p>
    <p class="mt-2 font-lora text-pale-blue italic">Check back soon.</p>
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

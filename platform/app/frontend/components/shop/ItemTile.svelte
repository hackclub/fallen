<script lang="ts">
  import { shopItem } from '@/routes'
  import type { ShopItem } from '@/types'
  import ItemImage from './ItemImage.svelte'
  import PriceTag from './PriceTag.svelte'
  import StandingChip from './StandingChip.svelte'
  import type { Wallet } from './wallet'

  // One item in the shop's grid. Clicking opens its popup on the shop page (`onopen`); the link still works on its own.
  let {
    item,
    wallet,
    onopen,
    class: className = '',
  }: { item: ShopItem; wallet: Wallet | null; onopen: (event: MouseEvent) => void; class?: string } = $props()
</script>

<a
  href={shopItem(item.id).url}
  onclick={onopen}
  class={['tile group flex h-full flex-col px-5 pb-4', item.stock === 0 && 'opacity-80', className]}
>
  <div class="-mt-12 flex h-40 justify-center">
    <ItemImage
      {item}
      class="h-full max-w-[80%] transition-transform duration-300 ease-[cubic-bezier(0.34,1.56,0.64,1)] group-hover:-translate-y-1 group-hover:-rotate-3 motion-reduce:transition-none"
    />
  </div>
  <h3 class="mt-4 font-montserrat text-xl font-semibold tracking-[-0.02em] text-white">{item.name}</h3>
  {#if item.description}
    <p class="mt-1 line-clamp-2 text-sm text-pale-blue">{item.description}</p>
  {/if}
  <div class="min-h-4 flex-1"></div>
  <div class="flex flex-wrap items-center justify-between gap-2 border-t border-white/10 pt-3">
    <div class="flex items-center gap-3">
      <PriceTag price={item.price} />
      {#if item.stock !== null && item.stock > 0}
        <span class="text-sm text-sky-ice/60">{item.stock} left</span>
      {/if}
    </div>
    <StandingChip {item} {wallet} />
  </div>
</a>

<script lang="ts">
  import ImageOff from '@lucide/svelte/icons/image-off'
  import Plane from '@lucide/svelte/icons/plane'
  import Truck from '@lucide/svelte/icons/truck'
  import { Badge } from '@/components/admin/ui/badge'
  import { CATEGORY_LABELS } from './shop'

  // The item roughly as the shop shows it, for the editor's preview and the stock grid.
  let {
    name,
    description,
    price,
    category,
    ships,
    stock,
    imageUrl,
    muted = false,
  }: {
    name: string
    description: string
    price: number | string
    category: string
    ships: boolean
    stock: number | null
    imageUrl: string | null
    muted?: boolean
  } = $props()
</script>

<div
  class={[
    'overflow-hidden rounded-xl border border-border bg-card text-card-foreground shadow-sm transition-[filter,opacity]',
    muted && 'opacity-60 grayscale',
  ]}
>
  <div class="relative grid aspect-[4/3] place-items-center bg-muted">
    {#if imageUrl}
      <img src={imageUrl} alt="" class={['size-full object-contain p-6', stock === 0 && 'grayscale']} />
    {:else}
      <ImageOff class="size-8 text-muted-foreground" />
    {/if}
    <Badge variant="secondary" class="absolute top-3 left-3">{CATEGORY_LABELS[category] ?? category}</Badge>
  </div>
  <div class="space-y-1.5 p-4">
    <p class="truncate font-semibold">{name || 'Untitled item'}</p>
    <p class="line-clamp-2 min-h-10 text-sm text-muted-foreground">{description || 'No description yet.'}</p>
  </div>
  <div class="flex items-center justify-between border-t border-border px-4 py-2.5 text-sm">
    <span class="font-mono font-semibold tabular-nums">{price || 0} XP</span>
    <span class="flex items-center gap-1.5 text-muted-foreground">
      {#if category === 'event'}<Plane class="size-3.5" /> For people coming{:else if ships}<Truck
          class="size-3.5"
        /> Posted{:else}Digital{/if}
      {#if stock !== null}<span>· {stock === 0 ? 'Sold out' : `${stock} left`}</span>{/if}
    </span>
  </div>
</div>

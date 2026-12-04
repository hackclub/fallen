<script lang="ts" module>
  export { default as layout } from '@/layouts/AdminLayout.svelte'
</script>

<script lang="ts">
  import ImageOff from '@lucide/svelte/icons/image-off'
  import Package from '@lucide/svelte/icons/package'
  import Plus from '@lucide/svelte/icons/plus'
  import Star from '@lucide/svelte/icons/star'
  import Store from '@lucide/svelte/icons/store'
  import Link from '@/components/Link.svelte'
  import EmptyState from '@/components/admin/EmptyState.svelte'
  import { CATEGORY_LABELS } from '@/components/admin/shop/shop'
  import { Badge } from '@/components/admin/ui/badge'
  import { Button } from '@/components/admin/ui/button'
  import * as Card from '@/components/admin/ui/card'
  import { adminShopOrders, editAdminShopItem, newAdminShopItem } from '@/routes'
  import type { AdminShopItem } from '@/types'

  let { items, totals }: { items: AdminShopItem[]; totals?: Record<string, number> } = $props()

  const live = $derived(items.filter((item) => !item.discarded))
  const tiles = $derived([
    { label: 'In the shop', value: live.length, href: null },
    { label: 'Sold out', value: live.filter((item) => item.stock === 0).length, href: null },
    {
      label: 'To send',
      value: totals ? (totals.pending ?? 0) : '...',
      href: adminShopOrders.index().url,
    },
    {
      label: 'Sent',
      value: totals ? (totals.sent ?? 0) : '...',
      href: adminShopOrders.index({ query: { tab: 'sent' } }).url,
    },
  ])
</script>

<svelte:head><title>Shop · Fallen Admin</title></svelte:head>

<div class="mb-5 flex flex-wrap items-end justify-between gap-3">
  <div>
    <h1 class="text-2xl font-semibold tracking-tight">Shop</h1>
    <p class="text-sm text-muted-foreground">
      What the shop sells. Prices are XP, and XP past qualifying is $1 each.
    </p>
  </div>
  <div class="flex gap-2">
    <Button size="sm" variant="outline" href={adminShopOrders.index().url}>
      <Package data-icon="inline-start" /> Orders
    </Button>
    <Button size="sm" href={newAdminShopItem().url}><Plus data-icon="inline-start" /> New item</Button>
  </div>
</div>

<div class="mb-6 grid grid-cols-2 gap-4 md:grid-cols-4">
  {#each tiles as tile (tile.label)}
    <Card.Root class={tile.href ? 'transition-colors hover:bg-muted/50' : ''}>
      <Card.Header>
        <Card.Description>
          {#if tile.href}<Link href={tile.href} class="hover:underline">{tile.label}</Link
            >{:else}{tile.label}{/if}
        </Card.Description>
        <Card.Title class="font-mono text-2xl">{tile.value}</Card.Title>
      </Card.Header>
    </Card.Root>
  {/each}
</div>

{#if items.length === 0}
  <EmptyState icon={Store} title="Nothing in the shop yet" description="Add the first item to open it up.">
    <Button size="sm" class="mt-2" href={newAdminShopItem().url}>
      <Plus data-icon="inline-start" /> New item
    </Button>
  </EmptyState>
{:else}
  <ul class="grid grid-cols-2 gap-4 sm:grid-cols-3 lg:grid-cols-4 xl:grid-cols-5">
    {#each items as item (item.id)}
      <li>
        <Link
          href={editAdminShopItem(item.id)}
          prefetch
          cacheFor="10s"
          class={[
            'group flex h-full flex-col rounded-xl border border-border bg-card p-3 transition-[background-color,transform] duration-200 hover:-translate-y-0.5 hover:bg-muted/40',
            item.discarded && 'opacity-55 grayscale',
          ]}
        >
          <div
            class="relative grid aspect-square place-items-center rounded-lg bg-muted transition-[border-radius] duration-300 group-hover:rounded-2xl"
          >
            {#if item.image_url}
              <img
                src={item.image_url}
                alt=""
                class={[
                  'size-full object-contain p-4 transition-transform duration-300 group-hover:scale-105',
                  item.stock === 0 && 'grayscale',
                ]}
              />
            {:else}
              <ImageOff class="size-7 text-muted-foreground" />
            {/if}
            <span
              class="absolute top-2 left-2 rounded-full bg-background/90 px-2 py-0.5 font-mono text-xs font-semibold tabular-nums shadow-sm"
            >
              {item.price} XP
            </span>
            {#if item.featured}
              <Star
                class="absolute top-2 right-2 size-4 fill-amber-400 text-amber-500"
                aria-label="Featured"
              />
            {/if}
            <span
              class={[
                'absolute right-2 bottom-1 font-mono text-2xl font-bold tabular-nums',
                item.stock === 0 ? 'text-destructive' : 'text-foreground/80',
              ]}
              title={item.stock === null ? 'No stock limit' : `${item.stock} in stock`}
            >
              {item.stock === null ? '∞' : `×${item.stock}`}
            </span>
          </div>
          <p class="mt-3 truncate text-sm font-medium group-hover:underline">{item.name}</p>
          <div class="mt-1.5 flex flex-wrap items-center gap-1.5">
            <Badge variant="outline" class="text-[10px]">{CATEGORY_LABELS[item.category]}</Badge>
            {#if item.discarded}<Badge variant="secondary" class="text-[10px]">Archived</Badge>{/if}
            {#if item.pending_orders > 0}
              <Badge class="bg-amber-400/90 text-[10px] text-amber-950 hover:bg-amber-400/90">
                {item.pending_orders} to send
              </Badge>
            {/if}
            {#if item.per_person_limit !== null}
              <span class="text-[11px] text-muted-foreground">max {item.per_person_limit} each</span>
            {/if}
          </div>
        </Link>
      </li>
    {/each}
  </ul>
{/if}

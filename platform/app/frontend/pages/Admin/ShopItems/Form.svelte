<script lang="ts" module>
  export { default as layout } from '@/layouts/AdminLayout.svelte'
</script>

<script lang="ts">
  import { router, useForm } from '@inertiajs/svelte'
  import ArrowLeft from '@lucide/svelte/icons/arrow-left'
  import Archive from '@lucide/svelte/icons/archive'
  import ImagePlus from '@lucide/svelte/icons/image-plus'
  import Trash2 from '@lucide/svelte/icons/trash-2'
  import X from '@lucide/svelte/icons/x'
  import Link from '@/components/Link.svelte'
  import ItemPreview from '@/components/admin/shop/ItemPreview.svelte'
  import { CATEGORY_LABELS } from '@/components/admin/shop/shop'
  import * as AlertDialog from '@/components/admin/ui/alert-dialog'
  import { Badge } from '@/components/admin/ui/badge'
  import { Button } from '@/components/admin/ui/button'
  import * as Card from '@/components/admin/ui/card'
  import { Input } from '@/components/admin/ui/input'
  import { Label } from '@/components/admin/ui/label'
  import { Switch } from '@/components/admin/ui/switch'
  import { Textarea } from '@/components/admin/ui/textarea'
  import { adminShopItem, adminShopItems } from '@/routes'
  import type { AdminShopItem } from '@/types'

  let { item, categories }: { item: AdminShopItem | null; categories: string[] } = $props()

  const CATEGORY_HINTS: Record<string, string> = {
    general: 'Paid from the balance. The balance has to cover it.',
    event:
      'For the trip, like a hotel night. Needs them to say they’re coming and enough approved XP, and can be bought before the balance exists. Dropped if they don’t qualify.',
    travel: 'The travel stipend. Paid from the balance, which has to cover it.',
  }

  // Numbers stay strings while typed, so a blank stock or limit reaches the server as "no limit".
  // svelte-ignore state_referenced_locally
  const form = useForm({
    name: item?.name ?? '',
    description: item?.description ?? '',
    price: item ? String(item.price) : '',
    category: (item?.category ?? 'general') as string,
    ships: item?.ships ?? false,
    stock: item?.stock == null ? '' : String(item.stock),
    per_person_limit: item?.per_person_limit == null ? '' : String(item.per_person_limit),
    featured: item?.featured ?? false,
    internal_note: item?.internal_note ?? '',
    grant: item?.grant_cents == null ? '' : String(item.grant_cents / 100),
    options: [...(item?.options ?? [])],
    image: null as File | null,
    remove_image: false,
    restore: false,
  })

  let picked = $state<string | null>(null)
  let newOption = $state('')

  function addOption() {
    const option = newOption.trim().replace(/\s+/g, ' ')
    if (option && !form.options.includes(option)) form.options = [...form.options, option]
    newOption = ''
  }
  let confirmArchive = $state(false)
  let fileInput = $state<HTMLInputElement>()

  const imageUrl = $derived(picked ?? (form.remove_image ? null : (item?.image_url ?? null)))
  const errors = $derived(form.errors as Record<string, string | string[] | undefined>)
  const error = (key: string) => {
    const value = errors[key]
    return Array.isArray(value) ? value.join(', ') : value
  }

  function pick(event: Event) {
    const file = (event.currentTarget as HTMLInputElement).files?.[0] ?? null
    form.image = file
    form.remove_image = false
    if (picked) URL.revokeObjectURL(picked)
    picked = file ? URL.createObjectURL(file) : null
  }

  function removeImage() {
    form.image = null
    form.remove_image = true
    if (picked) URL.revokeObjectURL(picked)
    picked = null
    if (fileInput) fileInput.value = ''
  }

  function submit(restore = false) {
    form.restore = restore
    const request = form.transform(({ image, remove_image, restore, grant, ...fields }) => ({
      item: {
        ...fields,
        grant_cents: grant.trim() === '' ? '' : String(Math.round(Number(grant) * 100)),
        ships: fields.category === 'event' || grant.trim() !== '' ? false : fields.ships,
        options: fields.options.length ? fields.options : [''],
      },
      ...(image ? { image } : {}),
      remove_image: remove_image ? '1' : '0',
      restore: restore ? '1' : '0',
      ...(item ? { _method: 'patch' } : {}),
    }))
    request.post(item ? adminShopItem(item.id).url : adminShopItems.create().url, { forceFormData: true })
  }

  function archive() {
    if (!item) return
    router.delete(adminShopItems.destroy(item.id).url, { onFinish: () => (confirmArchive = false) })
  }
</script>

<svelte:head><title>{item ? item.name : 'New item'} · Shop · Fallen Admin</title></svelte:head>

<Link
  href={adminShopItems.index()}
  class="mb-4 inline-flex items-center gap-1 text-sm text-muted-foreground hover:text-foreground"
>
  <ArrowLeft class="size-4" /> Shop
</Link>

<form
  onsubmit={(event) => {
    event.preventDefault()
    submit()
  }}
  class="grid gap-6 lg:grid-cols-[minmax(0,20rem)_1fr]"
>
  <div class="space-y-4 lg:sticky lg:top-6 lg:self-start">
    <div class="flex items-center gap-2">
      <h1 class="text-2xl font-semibold tracking-tight">{item ? item.name : 'New item'}</h1>
      {#if item?.discarded}<Badge variant="secondary">Archived</Badge>{/if}
    </div>
    <ItemPreview
      name={form.name}
      description={form.description}
      price={form.price}
      category={form.category}
      ships={form.ships}
      stock={form.stock === '' ? null : Number(form.stock)}
      {imageUrl}
      muted={item?.discarded}
    />
    <div class="flex flex-wrap gap-2">
      <input
        bind:this={fileInput}
        type="file"
        accept="image/png,image/jpeg,image/webp,image/gif"
        class="hidden"
        onchange={pick}
      />
      <Button type="button" variant="outline" size="sm" onclick={() => fileInput?.click()}>
        <ImagePlus data-icon="inline-start" />
        {imageUrl ? 'Change picture' : 'Add picture'}
      </Button>
      {#if imageUrl}
        <Button type="button" variant="ghost" size="sm" onclick={removeImage}>
          <Trash2 data-icon="inline-start" /> Remove
        </Button>
      {/if}
    </div>
    <p class="text-xs text-muted-foreground">
      A cut-out on a transparent background looks best. PNG, JPEG, WebP or GIF, under 5 MB.
    </p>
    {#if error('image')}<p class="text-sm text-destructive">{error('image')}</p>{/if}
  </div>

  <div class="space-y-4">
    <Card.Root>
      <Card.Header><Card.Title>The item</Card.Title></Card.Header>
      <Card.Content class="space-y-4">
        <div class="space-y-1.5">
          <Label for="name">Name</Label>
          <Input id="name" bind:value={form.name} maxlength={80} required />
          {#if error('name')}<p class="text-sm text-destructive">{error('name')}</p>{/if}
        </div>
        <div class="space-y-1.5">
          <Label for="description">Description</Label>
          <Textarea id="description" bind:value={form.description} rows={4} maxlength={2000} />
          {#if error('description')}<p class="text-sm text-destructive">{error('description')}</p>{/if}
        </div>
        <div class="space-y-1.5">
          <Label for="price">Price (XP)</Label>
          <Input id="price" inputmode="numeric" bind:value={form.price} class="max-w-40 font-mono" required />
          {#if error('price')}<p class="text-sm text-destructive">{error('price')}</p>{/if}
        </div>
      </Card.Content>
    </Card.Root>

    <Card.Root>
      <Card.Header>
        <Card.Title>Kind</Card.Title>
        <Card.Description>{CATEGORY_HINTS[form.category]}</Card.Description>
      </Card.Header>
      <Card.Content class="space-y-4">
        <div class="inline-flex rounded-lg border border-border p-1" role="radiogroup" aria-label="Kind">
          {#each categories as category (category)}
            <button
              type="button"
              role="radio"
              aria-checked={form.category === category}
              class={[
                'rounded-md px-3 py-1.5 text-sm transition-colors',
                form.category === category
                  ? 'bg-foreground text-background'
                  : 'text-muted-foreground hover:text-foreground',
              ]}
              onclick={() => (form.category = category)}
            >
              {CATEGORY_LABELS[category] ?? category}
            </button>
          {/each}
        </div>
        {#if error('category')}<p class="text-sm text-destructive">{error('category')}</p>{/if}
        {#if form.category !== 'event' && form.grant.trim() === ''}
          <label class="flex items-start justify-between gap-4 rounded-lg border border-border p-3">
            <span>
              <span class="block text-sm font-medium">Posted to them</span>
              <span class="block text-sm text-muted-foreground">
                Buyers share their address with Hack Club Auth first, and the order keeps a copy.
              </span>
            </span>
            <Switch checked={form.ships} onCheckedChange={(value) => (form.ships = value)} />
          </label>
        {/if}
      </Card.Content>
    </Card.Root>

    <Card.Root>
      <Card.Header>
        <Card.Title>HCB card grant</Card.Title>
        <Card.Description>
          For things like eSIM grants. Each one bought is sent as an HCB card grant of this much, its own
          card, once automatic shop grants are on. Blank means staff fulfil it by hand.
        </Card.Description>
      </Card.Header>
      <Card.Content class="space-y-1.5">
        <Label for="grant">Per one ($)</Label>
        <Input
          id="grant"
          inputmode="decimal"
          placeholder="None"
          bind:value={form.grant}
          class="max-w-40 font-mono"
        />
        {#if error('grant_cents')}<p class="text-sm text-destructive">{error('grant_cents')}</p>{/if}
      </Card.Content>
    </Card.Root>

    <Card.Root>
      <Card.Header>
        <Card.Title>Options</Card.Title>
        <Card.Description>
          Like dates or sizes. Buyers tick the ones they want, each costs the price, and nobody gets the same
          one twice. None means they pick how many.
        </Card.Description>
      </Card.Header>
      <Card.Content class="space-y-3">
        {#if form.options.length}
          <div class="flex flex-wrap gap-2">
            {#each form.options as option (option)}
              <Badge variant="secondary" class="gap-1 py-1 pr-1 pl-2.5 text-sm">
                {option}
                <button
                  type="button"
                  class="rounded-sm p-0.5 text-muted-foreground hover:text-foreground"
                  aria-label="Remove {option}"
                  onclick={() => (form.options = form.options.filter((o) => o !== option))}
                >
                  <X class="size-3.5" />
                </button>
              </Badge>
            {/each}
          </div>
        {/if}
        <div class="flex max-w-sm gap-2">
          <Input
            bind:value={newOption}
            maxlength={40}
            placeholder="10/12"
            aria-label="New option"
            onkeydown={(event) => {
              if (event.key === 'Enter') {
                event.preventDefault()
                addOption()
              }
            }}
          />
          <Button type="button" variant="outline" disabled={!newOption.trim()} onclick={addOption}>Add</Button
          >
        </div>
        {#if error('options')}<p class="text-sm text-destructive">{error('options')}</p>{/if}
      </Card.Content>
    </Card.Root>

    <Card.Root>
      <Card.Header>
        <Card.Title>Limits</Card.Title>
        <Card.Description>Blank means no limit.</Card.Description>
      </Card.Header>
      <Card.Content class="grid gap-4 sm:grid-cols-2">
        <div class="space-y-1.5">
          <Label for="stock">Stock</Label>
          <Input id="stock" inputmode="numeric" placeholder="∞" bind:value={form.stock} class="font-mono" />
          <p class="text-xs text-muted-foreground">
            Goes down as people buy, and back up when an order is cancelled.
          </p>
          {#if error('stock')}<p class="text-sm text-destructive">{error('stock')}</p>{/if}
        </div>
        <div class="space-y-1.5">
          <Label for="limit">Most one person can get</Label>
          <Input
            id="limit"
            inputmode="numeric"
            placeholder="∞"
            bind:value={form.per_person_limit}
            class="font-mono"
          />
          {#if error('per_person_limit')}<p class="text-sm text-destructive">
              {error('per_person_limit')}
            </p>{/if}
        </div>
      </Card.Content>
    </Card.Root>

    <Card.Root>
      <Card.Content class="space-y-4 pt-6">
        <label class="flex items-start justify-between gap-4">
          <span>
            <span class="block text-sm font-medium">Feature in the shop</span>
            <span class="block text-sm text-muted-foreground">Shown big at the top of the shop.</span>
          </span>
          <Switch checked={form.featured} onCheckedChange={(value) => (form.featured = value)} />
        </label>
        <div class="space-y-1.5">
          <Label for="note">Note for staff</Label>
          <Textarea
            id="note"
            bind:value={form.internal_note}
            rows={3}
            maxlength={2000}
            placeholder="Where to order it, sizes to check, anything the buyer never sees."
          />
          {#if error('internal_note')}<p class="text-sm text-destructive">{error('internal_note')}</p>{/if}
        </div>
      </Card.Content>
    </Card.Root>

    <div class="flex flex-wrap items-center justify-between gap-3">
      <div class="flex gap-2">
        <Button type="submit" disabled={form.processing}>{item ? 'Save' : 'Add to the shop'}</Button>
        {#if item?.discarded}
          <Button type="button" variant="outline" disabled={form.processing} onclick={() => submit(true)}>
            Save and put back in the shop
          </Button>
        {/if}
      </div>
      {#if item && !item.discarded}
        <AlertDialog.Root bind:open={confirmArchive}>
          <AlertDialog.Trigger>
            {#snippet child({ props })}
              <Button {...props} type="button" variant="ghost" class="text-destructive">
                <Archive data-icon="inline-start" /> Take out of the shop
              </Button>
            {/snippet}
          </AlertDialog.Trigger>
          <AlertDialog.Content>
            <AlertDialog.Header>
              <AlertDialog.Title>Take {item.name} out of the shop?</AlertDialog.Title>
              <AlertDialog.Description>
                Nobody can buy it any more. Orders already placed are kept, and you can put it back later.
              </AlertDialog.Description>
            </AlertDialog.Header>
            <AlertDialog.Footer>
              <AlertDialog.Cancel>Keep it</AlertDialog.Cancel>
              <AlertDialog.Action onclick={archive}>Take it out</AlertDialog.Action>
            </AlertDialog.Footer>
          </AlertDialog.Content>
        </AlertDialog.Root>
      {/if}
    </div>
  </div>
</form>

<script lang="ts">
  import { page } from '@inertiajs/svelte'
  import type { Snippet } from 'svelte'
  import Morph from '@/components/admin/Morph.svelte'
  import * as Card from '@/components/admin/ui/card'
  import Skeleton from '@/components/Skeleton.svelte'

  // A number on a card. `value` undefined shows a skeleton while a deferred prop loads, with one for the hint line
  // too when the tile has one (`hinted`), so the card doesn't grow when the hint comes with the number.
  let {
    label,
    value,
    hint,
    hinted = false,
    tone = 'default',
    icon,
  }: {
    label: string
    value: string | number | undefined
    hint?: string
    hinted?: boolean
    tone?: 'default' | 'bad' | 'warn' | 'good'
    icon?: Snippet
  } = $props()

  const toneClass = {
    default: '',
    bad: 'text-destructive',
    warn: 'text-amber-600 dark:text-amber-400',
    good: 'text-emerald-600 dark:text-emerald-400',
  }
</script>

<Card.Root class="h-full gap-2">
  <Card.Header>
    <Card.Description class="flex items-center justify-between gap-2">
      {label}
      {@render icon?.()}
    </Card.Description>
    <Card.Title class="text-2xl tabular-nums {toneClass[tone]}">
      {#if value === undefined}
        <Skeleton class="h-8 w-20 rounded-md" />
      {:else}
        <!-- named by page and label, so coming back to the page starts from the number it showed -->
        <Morph text={value} id="{page.component} {label}" />
      {/if}
    </Card.Title>
    {#if hint}<p class="text-xs text-muted-foreground">{hint}</p>
    {:else if hinted && value === undefined}<div class="flex h-4 items-center">
        <Skeleton class="h-3 w-24 rounded-md" />
      </div>{/if}
  </Card.Header>
</Card.Root>

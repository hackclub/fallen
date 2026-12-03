<script lang="ts">
  import Skeleton from '@/components/Skeleton.svelte'
  import Morph from '@/components/admin/Morph.svelte'

  // A count after a LinkTabs label. While the count is a deferred prop still on its way (`count` undefined) it holds
  // a one-digit badge's space, and a 0 still shows (muted), so the tabs after it don't move when it lands.
  let {
    count,
    id,
    format = String,
    morph = false,
    class: className = 'bg-muted text-muted-foreground',
  }: {
    count: number | null | undefined
    // Morph's: the same tab's count starts from what it last showed when the page is mounted again
    id?: string
    format?: (n: number) => string
    // Rolls the number in with Morph; `format` is ignored then
    morph?: boolean
    class?: string
  } = $props()
</script>

{#if count === undefined}
  <Skeleton class="h-3.5 w-[18px] rounded-full" />
{:else if count !== null}
  <span
    class="rounded-full px-1.5 py-0.5 text-[10px] leading-none font-medium tabular-nums {count
      ? className
      : 'bg-muted text-muted-foreground'}"
    >{#if morph}<Morph text={count} {id} />{:else}{format(count)}{/if}</span
  >
{/if}

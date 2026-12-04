<script lang="ts">
  import { starPath } from '@/components/GoldFrame.svelte'

  // An item's cut-out picture, or the frame's gold star when it has none. Greyed out once it's sold out.
  let {
    item,
    eager = false,
    class: className = '',
  }: {
    item: { name: string; image_url: string | null; stock: number | null }
    eager?: boolean
    class?: string
  } = $props()
</script>

{#if item.image_url}
  <img
    src={item.image_url}
    alt={item.name}
    loading={eager ? 'eager' : 'lazy'}
    decoding="async"
    class={[
      'object-contain drop-shadow-[0_12px_18px_rgb(0_0_0/0.4)] select-none',
      item.stock === 0 && 'grayscale',
      className,
    ]}
  />
{:else}
  <svg
    viewBox="0 0 29.1 29.1"
    role="img"
    aria-label={item.name}
    class={[
      'rotate-45 p-[18%] text-gold drop-shadow-[0_6px_14px_rgb(0_0_0/0.35)]',
      item.stock === 0 && 'grayscale',
      className,
    ]}
  >
    <path d={starPath} fill="currentColor" />
  </svg>
{/if}

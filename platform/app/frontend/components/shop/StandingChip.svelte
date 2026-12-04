<script lang="ts">
  import type { ShopItem } from '@/types'
  import { standing, toneClass, type Wallet } from './wallet'

  // Whether they can get it, as a line of italic serif under the price.
  let { item, wallet }: { item: ShopItem; wallet: Wallet | null } = $props()
  const status = $derived(standing(item, wallet))
</script>

{#if status}
  <span class="inline-flex items-center gap-1.5 font-lora text-sm italic {toneClass[status.tone]}">
    <span class="size-1.5 rotate-45 rounded-[1px] bg-current" aria-hidden="true"></span>
    {status.label}
  </span>
{/if}

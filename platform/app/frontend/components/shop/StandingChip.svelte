<script lang="ts">
  import type { ShopItem } from '@/types'
  import { standing, toneClass, type Wallet } from './wallet'

  let { item, wallet }: { item: ShopItem; wallet: Wallet | null } = $props()
  const status = $derived(standing(item, wallet))
</script>

{#if status}
  <span
    class="inline-flex items-center gap-1 rounded-full px-2.5 py-0.5 font-montserrat text-xs font-semibold {toneClass[
      status.tone
    ]}"
  >
    {#if status.tone === 'ok'}<span aria-hidden="true">✓</span>{/if}
    {status.label}
  </span>
{/if}

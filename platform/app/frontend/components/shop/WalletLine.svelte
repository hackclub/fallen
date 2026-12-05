<script lang="ts">
  import type { Wallet } from './wallet'

  // The balance in big type. Below zero (before qualifying, or after buying event items on credit) it shows how much
  // more XP it takes to get back to zero instead.
  let { wallet }: { wallet: Wallet } = $props()

  const behind = $derived(wallet.balance < 0)
  const qualified = $derived(wallet.to_go === 0)
</script>

<div class="flex flex-wrap items-end justify-between gap-x-6 gap-y-2">
  <div>
    <p class="font-montserrat text-sm font-semibold text-cream/70">
      {behind ? 'Your balance starts in' : 'Your balance'}
    </p>
    <p class="font-display text-5xl leading-none text-white tabular-nums">
      {behind ? -wallet.balance : wallet.balance}<span
        class="ml-2 font-montserrat text-lg font-semibold text-cream">XP</span
      >
    </p>
  </div>
  <div class="max-w-md space-y-1 text-sm text-pale-blue">
    <p>
      {#if qualified}
        Every XP you have over {wallet.qualifying_xp} is $1 to spend here.
      {:else}
        Once you reach {wallet.qualifying_xp} XP, every XP after that is $1 to spend here.
      {/if}
      Buying things never lowers your XP.
    </p>
    {#if wallet.spent > 0 || wallet.funding > 0}
      <p>
        {#if wallet.spent > 0}You've spent {wallet.spent} XP in the shop.{/if}
        {#if wallet.funding > 0}{wallet.funding} XP went to funding your projects.{/if}
      </p>
    {/if}
  </div>
</div>

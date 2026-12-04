<script lang="ts">
  import type { Wallet } from './wallet'

  // The balance in big type. Before qualifying it doesn't exist yet, so this shows how far off it is instead.
  let { wallet }: { wallet: Wallet } = $props()

  const before = $derived(wallet.to_go > 0)
</script>

<div class="flex flex-wrap items-end justify-between gap-x-6 gap-y-2">
  <div>
    <p class="font-montserrat text-sm font-semibold text-cream/70">
      {before ? 'Your balance starts in' : 'Your balance'}
    </p>
    <p class="font-display text-5xl leading-none text-white tabular-nums">
      {before ? wallet.to_go : wallet.balance}<span
        class="ml-2 font-montserrat text-lg font-semibold text-cream">XP</span
      >
    </p>
  </div>
  <p class="max-w-md text-sm text-pale-blue">
    Every XP past {wallet.qualifying_xp} is $1 to spend here. Spending never touches your pet.
    {#if wallet.spent > 0}{wallet.spent} XP spent{before ? ' from it already' : ' so far'}.{/if}
    {#if wallet.funding > 0}{wallet.funding} XP went to project funding.{/if}
  </p>
</div>

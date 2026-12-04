<script lang="ts">
  import type { Wallet } from './wallet'

  // The balance in big serif type. Before qualifying it doesn't exist yet, so this shows how far off it is instead.
  let { wallet }: { wallet: Wallet } = $props()

  const before = $derived(wallet.to_go > 0)
</script>

<div class="flex flex-wrap items-end justify-between gap-x-8 gap-y-3">
  <div>
    <p class="font-lora text-sm tracking-[0.18em] text-saffron uppercase">
      {before ? 'Your balance starts in' : 'Your balance'}
    </p>
    <p
      class="mt-1 font-lora text-5xl font-bold text-parchment tabular-nums text-shadow-md text-shadow-dark-purple/50"
    >
      {before ? wallet.to_go : wallet.balance}<span class="ml-2 text-xl font-semibold text-gold">XP</span>
    </p>
  </div>
  <p class="max-w-md font-lora text-pale-blue italic">
    Every XP past {wallet.qualifying_xp} is $1 to spend here. Spending never touches your pet.
    {#if wallet.spent > 0}{wallet.spent} XP spent{before ? ' from it already' : ' so far'}.{/if}
    {#if wallet.funding > 0}{wallet.funding} XP went to project funding.{/if}
  </p>
</div>

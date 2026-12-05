<script lang="ts">
  import { starPath } from '@/components/GoldFrame.svelte'
  import type { Wallet } from './wallet'

  // The balance as a road: the first stretch (to qualifying_xp) gets them to the event, everything past the star is
  // theirs to spend, and what they've bought is cut out of that second stretch only, so it's plain that buying never
  // touches the first.
  let { wallet }: { wallet: Wallet } = $props()

  const earned = $derived(Math.max(wallet.xp - wallet.qualifying_xp, 0))
  const costs = $derived(wallet.spent + wallet.funding)
  const paid = $derived(Math.min(costs, earned))
  const owed = $derived(costs - paid)
  const left = $derived(earned - paid)
  // The second stretch's scale, in XP: room past what they have, so the end of the bar isn't the end of the road.
  const span = $derived(Math.max(Math.max(earned, costs) * 1.25, 300))
  const pct = (xp: number) => `${(xp / span) * 100}%`
  const behind = $derived(wallet.balance < 0)
</script>

<div>
  <div class="flex flex-wrap items-end justify-between gap-x-6 gap-y-1">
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
    {#if !behind}
      <p class="font-lora text-lg text-mint italic">that's ${wallet.balance} to spend</p>
    {/if}
  </div>

  <div class="relative mt-6 grid grid-cols-2 gap-x-7" aria-hidden="true">
    <!-- Qualifying -->
    <div class="relative h-3 rounded-full bg-white/15">
      <div
        class="h-full rounded-full bg-saffron shadow-[0_0_12px_var(--color-saffron)]"
        style:width="{Math.min(wallet.xp / wallet.qualifying_xp, 1) * 100}%"
      ></div>
    </div>
    <!-- Balance: bought (paid for, then promised out of XP not earned yet), then what's left -->
    <div class="relative flex h-3 overflow-hidden rounded-full bg-white/15">
      {#if paid}<div class="spent h-full shrink-0" style:width={pct(paid)}></div>{/if}
      {#if owed}<div class="spent owed h-full shrink-0" style:width={pct(owed)}></div>{/if}
      {#if left}
        <div
          class="h-full shrink-0 rounded-r-full bg-mint shadow-[0_0_12px_var(--color-mint)]"
          style:width={pct(left)}
        ></div>
      {/if}
    </div>
    <svg
      viewBox="0 0 29.1 29.1"
      class={[
        'absolute top-1/2 left-1/2 size-6 -translate-1/2 rotate-45',
        wallet.to_go ? 'text-white/40' : 'text-saffron drop-shadow-[0_0_6px_var(--color-saffron)]',
      ]}
    >
      <path d={starPath} fill="currentColor" />
    </svg>
  </div>

  <div class="mt-3 grid grid-cols-2 gap-x-7 text-sm">
    <div>
      <p class="font-montserrat font-semibold text-saffron">Getting to the event</p>
      <p class="text-pale-blue tabular-nums">
        {wallet.to_go
          ? `${wallet.xp} of ${wallet.qualifying_xp} XP`
          : `Done: you've passed ${wallet.qualifying_xp} XP`}
      </p>
    </div>
    <div>
      <p class="font-montserrat font-semibold text-mint">Yours to spend</p>
      <p class="text-pale-blue">Every XP past {wallet.qualifying_xp} is $1. Buying never lowers your XP.</p>
      {#if costs || left}
        <p class="mt-1 flex flex-wrap items-center gap-x-4 gap-y-1 text-pale-blue tabular-nums">
          {#if wallet.spent}<span class="flex items-center gap-2"
              ><span class="spent inline-block h-2.5 w-5 rounded-full"></span>{wallet.spent} XP spent</span
            >{/if}
          {#if wallet.funding}<span class="flex items-center gap-2"
              ><span class="spent inline-block h-2.5 w-5 rounded-full"></span>{wallet.funding} XP of project funding</span
            >{/if}
          {#if left}<span class="flex items-center gap-2"
              ><span class="inline-block h-2.5 w-5 rounded-full bg-mint"></span>{left} XP left</span
            >{/if}
        </p>
      {/if}
    </div>
  </div>
</div>

<style>
  .spent {
    background: repeating-linear-gradient(-45deg, var(--color-gold) 0 3px, rgb(218 183 113 / 0.45) 3px 6px);
  }
  .owed {
    opacity: 0.45;
  }
</style>

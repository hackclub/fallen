<script lang="ts">
  import { starPath } from '@/components/GoldFrame.svelte'
  import type { Wallet } from './wallet'

  // The balance as one track: up to the star (qualifying_xp) gets them to the event, past it is theirs to spend in
  // the shop, XP for XP. What they've bought is taken out of the second stretch only, so buying never touches the first.
  let { wallet }: { wallet: Wallet } = $props()

  // Where the star sits along the track, in %.
  const GATE = 58

  const earned = $derived(Math.max(wallet.xp - wallet.qualifying_xp, 0))
  const costs = $derived(wallet.spent + wallet.funding)
  const paid = $derived(Math.min(costs, earned))
  const owed = $derived(costs - paid)
  const left = $derived(earned - paid)
  // The second stretch's scale, in XP, with room past what they have so the fill doesn't look finished.
  const span = $derived(Math.max(Math.max(earned, costs) * 1.3, 300))
  const at = (xp: number) => GATE + (xp / span) * (100 - GATE)
  const behind = $derived(wallet.balance < 0)
</script>

<div class="flex flex-wrap items-end justify-between gap-x-8 gap-y-2">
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
  <p class="max-w-sm font-lora text-base text-parchment italic md:text-right">
    Every XP you earn past {wallet.qualifying_xp} is yours to spend here.
  </p>
</div>

<div class="relative mt-7" aria-hidden="true">
  <div class="track relative h-4 overflow-hidden rounded-full">
    <div
      class="seg absolute inset-y-0 left-0 rounded-l-full bg-saffron"
      style:width="{(Math.min(wallet.xp, wallet.qualifying_xp) / wallet.qualifying_xp) * GATE}%"
    ></div>
    {#if paid}
      <div class="absolute inset-y-0 bg-white/20" style:left="{GATE}%" style:width="{at(paid) - GATE}%"></div>
    {/if}
    {#if owed}
      <div
        class="absolute inset-y-0.5 rounded-full border border-dashed border-parchment/50"
        style:left="{at(paid)}%"
        style:width="{at(paid + owed) - at(paid)}%"
      ></div>
    {/if}
    {#if left}
      <div
        class="seg glow absolute inset-y-0 rounded-r-full bg-parchment"
        style:left="{at(paid)}%"
        style:width="{at(paid + left) - at(paid)}%"
      ></div>
    {/if}
  </div>
  <!-- set into the track like a gem: a dark rim cuts it out of the fill on both sides -->
  <svg
    viewBox="-3 -3 35.1 35.1"
    class={[
      'absolute top-1/2 size-7 -translate-1/2 rotate-45',
      wallet.to_go ? 'text-[#2f3a80]' : 'text-cream',
    ]}
    style:left="{GATE}%"
  >
    <path
      d={starPath}
      fill="currentColor"
      stroke="#121a4f"
      stroke-width="5"
      stroke-linejoin="round"
      paint-order="stroke"
    />
  </svg>
</div>

<div class="relative mt-3 flex flex-wrap gap-y-1 text-sm">
  <!-- 58% is GATE: the left label sits under the first stretch on wider screens -->
  <p class="w-full text-pale-blue tabular-nums sm:w-[58%]">
    {#if wallet.to_go}
      <span class="font-semibold text-saffron">{wallet.xp}</span> / {wallet.qualifying_xp} XP to qualify
    {:else}
      <span class="font-semibold text-saffron">Qualified</span>
    {/if}
  </p>
  <p class="flex flex-1 flex-wrap gap-x-4 gap-y-1 text-pale-blue tabular-nums sm:justify-end sm:pl-5">
    {#if costs}
      <span class="flex items-center gap-1.5"
        ><span class="size-2.5 rounded-full bg-white/30"></span>{costs} spent</span
      >
    {/if}
    {#if left}
      <span class="flex items-center gap-1.5"
        ><span class="size-2.5 rounded-full bg-parchment"></span>{left} to spend</span
      >
    {/if}
  </p>
</div>

<style>
  .track {
    background: rgb(12 18 56 / 0.55);
    box-shadow:
      inset 0 2px 4px rgb(0 0 0 / 0.45),
      0 0 0 1px rgb(255 255 255 / 0.08);
  }
  /* a glassy shine along the top of each fill */
  .seg {
    background-image: linear-gradient(to bottom, rgb(255 255 255 / 0.4), rgb(255 255 255 / 0) 55%);
  }
  .glow {
    box-shadow: 0 0 14px rgb(247 221 166 / 0.6);
  }
</style>

<script lang="ts">
  // The gold price tag from the landing page's store (Store.svelte).
  let { price, class: className = '' }: { price: number; class?: string } = $props()
</script>

<span
  class="inline-flex items-baseline gap-1 rounded-full bg-gold px-3 py-0.5 font-lora font-bold text-dark-blue tabular-nums shadow-[0_2px_10px_rgb(218_183_113/0.35)] {className}"
>
  {price}<span class="text-[0.75em] tracking-wide">XP</span>
</span>

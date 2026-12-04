<script lang="ts">
  import { inFlight } from '@/lib/grantSends.svelte'
  import type { AdminGrantPayout } from '@/types'

  let { payout }: { payout: AdminGrantPayout } = $props()

  // Pressed here and not settled yet: shown as under way before the job has even picked it up.
  const pressed = $derived(inFlight.get(payout.id)?.kind)
  const state = $derived.by(() => {
    if (pressed === 'send') return { label: 'On its way', tone: 'moving' }
    if (pressed === 'check') return { label: 'Asking HCB', tone: 'moving' }
    if (payout.status === 'sending')
      return {
        label: payout.stuck || payout.error ? 'No answer from HCB' : 'On its way',
        tone: payout.stuck || payout.error ? 'bad' : 'moving',
      }
    if (payout.status === 'sent')
      return { label: payout.via === 'manual' ? 'Sent by hand' : 'Sent', tone: 'good' }
    if (payout.status === 'failed' || payout.error) return { label: "Didn't go through", tone: 'bad' }
    return { label: 'Waiting', tone: 'idle' }
  })
  const DOT = {
    idle: 'bg-zinc-300 dark:bg-zinc-600',
    moving: 'bg-sky-500 animate-pulse',
    good: 'bg-emerald-500',
    bad: 'bg-red-500',
  }
</script>

<div class="flex max-w-72 flex-col gap-0.5">
  <span class="inline-flex items-center gap-1.5 text-sm">
    <span class="size-1.5 shrink-0 rounded-full {DOT[state.tone as keyof typeof DOT]}"></span>{state.label}
  </span>
  {#if payout.error && !pressed && payout.status !== 'sent'}
    <span class="line-clamp-2 pl-3 text-xs whitespace-normal text-muted-foreground" title={payout.error}
      >{payout.error}</span
    >
  {/if}
</div>

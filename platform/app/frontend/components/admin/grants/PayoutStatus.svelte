<script lang="ts">
  import LoaderCircle from '@lucide/svelte/icons/loader-circle'
  import { inFlight } from '@/lib/grantSends.svelte'
  import type { AdminGrantPayout } from '@/types'

  let { payout }: { payout: AdminGrantPayout } = $props()
  const STYLES = {
    pending: 'bg-zinc-100 text-zinc-700 dark:bg-zinc-800 dark:text-zinc-300',
    sending: 'bg-sky-100 text-sky-700 dark:bg-sky-950 dark:text-sky-300',
    sent: 'bg-emerald-100 text-emerald-700 dark:bg-emerald-950 dark:text-emerald-400',
    failed: 'bg-red-100 text-red-700 dark:bg-red-950 dark:text-red-400',
  }
  // Pressed here and not settled yet: shown as under way before the job has even picked it up.
  const pressed = $derived(inFlight.get(payout.id)?.kind)
  const status = $derived(pressed === 'send' ? 'sending' : payout.status)
  const label = $derived(
    pressed === 'check'
      ? 'checking HCB'
      : status === 'pending'
        ? 'unsent'
        : status === 'sent' && payout.via === 'manual'
          ? 'sent by hand'
          : status,
  )
</script>

<span class="flex flex-col gap-0.5">
  <span
    class="inline-flex w-fit items-center gap-1 rounded px-1.5 py-0.5 text-[11px] font-medium capitalize {STYLES[
      pressed === 'check' ? 'sending' : status
    ]}"
    >{#if pressed}<LoaderCircle class="size-3 animate-spin" />{/if}{label}</span
  >
  {#if payout.error && !pressed}<span class="max-w-80 text-xs text-red-600">{payout.error}</span>{/if}
</span>

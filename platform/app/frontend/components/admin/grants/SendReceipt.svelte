<script lang="ts">
  import * as AlertDialog from '@/components/admin/ui/alert-dialog'
  import { money } from '@/lib/submission'
  import type { AdminGrantPayout } from '@/types'

  // What's about to be paid, laid out like a receipt: who, for what, how much. One payout gets the amount large;
  // several get a line each and a total.
  let {
    payouts,
    open = $bindable(false),
    retry = false,
    onconfirm,
  }: { payouts: AdminGrantPayout[]; open?: boolean; retry?: boolean; onconfirm: () => void } = $props()

  const cents = $derived(payouts.reduce((sum, p) => sum + p.amount_cents, 0))
  const one = $derived(payouts.length === 1 ? payouts[0] : null)

  function confirm() {
    open = false
    onconfirm()
  }
</script>

<AlertDialog.Root bind:open>
  <AlertDialog.Content class="gap-0 overflow-hidden p-0 sm:max-w-md">
    {#if one}
      <div class="flex flex-col items-center px-6 pt-8 pb-6 text-center">
        <img src={one.recipient.avatar} alt="" class="size-14 rounded-full bg-muted object-cover" />
        <AlertDialog.Title class="mt-3 text-base font-semibold">{one.recipient.name}</AlertDialog.Title>
        <AlertDialog.Description class="text-sm text-muted-foreground">{one.email}</AlertDialog.Description>
        <div class="mt-5 text-4xl font-semibold tracking-tight tabular-nums">{money(one.amount_cents)}</div>
        <div class="mt-1 text-sm text-muted-foreground">for {one.project_title}</div>
        {#if retry && one.error}
          <p class="mt-4 max-w-80 text-xs text-muted-foreground">
            Last try: {one.error}
          </p>
        {/if}
      </div>
    {:else}
      <div class="px-6 pt-6 pb-2">
        <AlertDialog.Title class="text-base font-semibold">Send to {payouts.length} people</AlertDialog.Title>
        <AlertDialog.Description class="sr-only">Each one gets an HCB card grant.</AlertDialog.Description>
      </div>
      <ul class="max-h-80 overflow-y-auto px-6">
        {#each payouts as payout (payout.id)}
          <li class="flex items-center gap-3 border-b py-2.5 last:border-b-0">
            <img
              src={payout.recipient.avatar}
              alt=""
              class="size-7 shrink-0 rounded-full bg-muted object-cover"
            />
            <div class="min-w-0 flex-1">
              <div class="truncate text-sm font-medium">{payout.recipient.name}</div>
              <div class="truncate text-xs text-muted-foreground">{payout.project_title}</div>
            </div>
            <span class="text-sm tabular-nums">{money(payout.amount_cents)}</span>
          </li>
        {/each}
      </ul>
      <div class="mx-6 flex items-baseline justify-between border-t py-3">
        <span class="text-sm text-muted-foreground">Total</span>
        <span class="text-xl font-semibold tabular-nums">{money(cents)}</span>
      </div>
    {/if}
    <AlertDialog.Footer class="m-0 px-6 py-4">
      <AlertDialog.Cancel>Cancel</AlertDialog.Cancel>
      <AlertDialog.Action onclick={confirm}>{retry ? 'Try again' : 'Send'} {money(cents)}</AlertDialog.Action>
    </AlertDialog.Footer>
  </AlertDialog.Content>
</AlertDialog.Root>

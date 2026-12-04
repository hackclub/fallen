<script lang="ts">
  import { router } from '@inertiajs/svelte'
  import * as AlertDialog from '@/components/admin/ui/alert-dialog'
  import { Button } from '@/components/admin/ui/button'
  import { Input } from '@/components/admin/ui/input'
  import { inFlight, start } from '@/lib/grantSends.svelte'
  import { money } from '@/lib/submission'
  import { checkAdminGrant, markSentAdminGrant, sendNowAdminGrant } from '@/routes'
  import type { AdminGrantPayout } from '@/types'

  let { payout, canSend }: { payout: AdminGrantPayout; canSend: boolean } = $props()
  let reference = $state('')
  let sendOpen = $state(false)
  let markOpen = $state(false)

  const busy = $derived(inFlight.has(payout.id))

  // The dialog closes as soon as it's pressed; the row's status takes it from there.
  function send() {
    sendOpen = false
    start('send', payout, sendNowAdminGrant(payout.id).url)
  }

  function markSent() {
    markOpen = false
    router.post(
      markSentAdminGrant(payout.id).url,
      { reference },
      { preserveScroll: true, only: ['payouts', 'pagy', 'totals'] },
    )
  }
</script>

{#if !busy}
  <div class="flex flex-wrap justify-end gap-1.5">
    {#if payout.status === 'pending' && canSend}
      <AlertDialog.Root bind:open={sendOpen}>
        <AlertDialog.Trigger>
          {#snippet child({ props })}<Button {...props} size="sm">Send via HCB</Button>{/snippet}
        </AlertDialog.Trigger>
        <AlertDialog.Content>
          <AlertDialog.Header>
            <AlertDialog.Title
              >Send {money(payout.amount_cents)} to {payout.recipient.name}?</AlertDialog.Title
            >
            <AlertDialog.Description>
              It goes to {payout.email} as an HCB card grant: a new card if they have none, or a top-up of theirs.
            </AlertDialog.Description>
          </AlertDialog.Header>
          <AlertDialog.Footer>
            <AlertDialog.Cancel>Cancel</AlertDialog.Cancel>
            <AlertDialog.Action onclick={send}>Send it</AlertDialog.Action>
          </AlertDialog.Footer>
        </AlertDialog.Content>
      </AlertDialog.Root>
    {/if}
    {#if (payout.status === 'failed' || payout.status === 'sending') && canSend}
      <Button
        size="sm"
        variant="outline"
        title="Reads HCB: marks it sent if the money is there, back to unsent if it isn't"
        onclick={() => start('check', payout, checkAdminGrant(payout.id).url)}>Check HCB</Button
      >
    {/if}
    {#if payout.status !== 'sent'}
      <AlertDialog.Root bind:open={markOpen}>
        <AlertDialog.Trigger>
          {#snippet child({ props })}<Button {...props} size="sm" variant="ghost">Mark sent</Button>{/snippet}
        </AlertDialog.Trigger>
        <AlertDialog.Content>
          <AlertDialog.Header>
            <AlertDialog.Title>Sent on HCB by hand?</AlertDialog.Title>
            <AlertDialog.Description
              >For a grant you made on HCB yourself, or a failed send that did go through.</AlertDialog.Description
            >
          </AlertDialog.Header>
          <Input bind:value={reference} placeholder="HCB card grant id or link (optional)" />
          <AlertDialog.Footer>
            <AlertDialog.Cancel>Cancel</AlertDialog.Cancel>
            <AlertDialog.Action onclick={markSent}>Mark sent</AlertDialog.Action>
          </AlertDialog.Footer>
        </AlertDialog.Content>
      </AlertDialog.Root>
    {/if}
  </div>
{/if}

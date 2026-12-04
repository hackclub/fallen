<script lang="ts">
  import { router } from '@inertiajs/svelte'
  import Ellipsis from '@lucide/svelte/icons/ellipsis'
  import * as AlertDialog from '@/components/admin/ui/alert-dialog'
  import { Button } from '@/components/admin/ui/button'
  import * as DropdownMenu from '@/components/admin/ui/dropdown-menu'
  import { Input } from '@/components/admin/ui/input'
  import SendReceipt from '@/components/admin/grants/SendReceipt.svelte'
  import { check, inFlight, send } from '@/lib/grantSends.svelte'
  import { markSentAdminGrant } from '@/routes'
  import type { AdminGrantPayout } from '@/types'

  let { payout, canSend }: { payout: AdminGrantPayout; canSend: boolean } = $props()
  let reference = $state('')
  let sendOpen = $state(false)
  let markOpen = $state(false)

  const busy = $derived(inFlight.has(payout.id))
  const retry = $derived(payout.status === 'failed' || (payout.status === 'pending' && !!payout.error))
  const sendable = $derived(canSend && (payout.status === 'pending' || payout.status === 'failed'))

  function markSent() {
    markOpen = false
    router.post(
      markSentAdminGrant(payout.id).url,
      { reference },
      { preserveScroll: true, only: ['payouts', 'pagy', 'totals'] },
    )
  }
</script>

{#if !busy && payout.status !== 'sent'}
  <div class="flex items-center justify-end gap-1">
    {#if sendable}
      <Button size="sm" variant={retry ? 'outline' : 'default'} onclick={() => (sendOpen = true)}
        >{retry ? 'Try again' : 'Send'}</Button
      >
      <SendReceipt payouts={[payout]} {retry} bind:open={sendOpen} onconfirm={() => send([payout])} />
    {/if}
    <DropdownMenu.Root>
      <DropdownMenu.Trigger>
        {#snippet child({ props })}
          <Button {...props} size="icon-sm" variant="ghost" aria-label="More"><Ellipsis /></Button>
        {/snippet}
      </DropdownMenu.Trigger>
      <DropdownMenu.Content align="end">
        {#if payout.status === 'sending' && canSend}
          <DropdownMenu.Item onclick={() => check(payout)}>Ask HCB what happened</DropdownMenu.Item>
        {/if}
        <DropdownMenu.Item onclick={() => (markOpen = true)}>Sent it on HCB myself</DropdownMenu.Item>
      </DropdownMenu.Content>
    </DropdownMenu.Root>
    <AlertDialog.Root bind:open={markOpen}>
      <AlertDialog.Content>
        <AlertDialog.Header>
          <AlertDialog.Title>Mark {payout.recipient.name}'s grant as sent?</AlertDialog.Title>
          <AlertDialog.Description>Nothing is sent from here.</AlertDialog.Description>
        </AlertDialog.Header>
        <Input bind:value={reference} placeholder="HCB card grant link (optional)" />
        <AlertDialog.Footer>
          <AlertDialog.Cancel>Cancel</AlertDialog.Cancel>
          <AlertDialog.Action onclick={markSent}>Mark sent</AlertDialog.Action>
        </AlertDialog.Footer>
      </AlertDialog.Content>
    </AlertDialog.Root>
  </div>
{/if}

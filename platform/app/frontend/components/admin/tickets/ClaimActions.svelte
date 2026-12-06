<script lang="ts">
  import { router } from '@inertiajs/svelte'
  import { Button } from '@/components/admin/ui/button'
  import { adminTicketClaim } from '@/routes'
  import type { AdminTicketClaim } from '@/types'

  // Approve or reject one ticket claim (Admin::TicketClaimsController#update). A decided claim can be changed.
  let { claim }: { claim: AdminTicketClaim } = $props()
  let busy = $state(false)

  function decide(status: 'approved' | 'rejected') {
    busy = true
    router.patch(
      adminTicketClaim(claim.id).url,
      { status },
      { preserveScroll: true, onFinish: () => (busy = false) },
    )
  }
</script>

<div class="flex justify-end gap-2">
  {#if claim.status !== 'approved'}
    <Button size="sm" disabled={busy} onclick={() => decide('approved')}>Approve</Button>
  {/if}
  {#if claim.status !== 'rejected'}
    <Button size="sm" variant="outline" disabled={busy} onclick={() => decide('rejected')}>Reject</Button>
  {/if}
</div>

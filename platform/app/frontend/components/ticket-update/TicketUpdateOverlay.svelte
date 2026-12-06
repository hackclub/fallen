<script module lang="ts">
  // Once heard it stays shut, even before the server's answer to that arrives.
  let done = false
</script>

<script lang="ts">
  import { onMount } from 'svelte'
  import { fade } from 'svelte/transition'
  import { router } from '@inertiajs/svelte'
  import type { Ticket } from '@/components/TicketBar.svelte'
  import { chunk } from '@/lib/chunks'
  import { shared } from '@/lib/shared.svelte'
  import { tour } from '@/lib/tour.svelte'
  import { ticketUpdate } from '@/routes'

  // The pet's note that the ticket rule changed, over the dashboard after the rest of the setup
  // (ApplicationController#setup_props), for people who could have seen the old wording. The dialog is imported only
  // then.
  let { ticket, deadline }: { ticket?: Ticket | null; deadline?: string } = $props()

  const user = $derived(shared().auth.user)
  const due = $derived(shared().setup?.step === 'ticket_update')
  let open = $state(false)

  onMount(() => {
    open = !done && due && !!ticket && !!deadline && !!user?.pet && !tour.open
  })

  const load = () => chunk(import('./TicketUpdate.svelte'))
  // The scene's own exit runs for 0.25s; let it finish before the overlay fades.
  const SCENE_EXIT_MS = 250

  function close() {
    done = true
    router.post(ticketUpdate(), {}, { preserveScroll: true, preserveState: true, only: ['setup', 'flash'] })
    setTimeout(() => (open = false), SCENE_EXIT_MS)
  }

  function portal(node: HTMLElement) {
    document.body.appendChild(node)
    return () => node.remove()
  }
</script>

{#if open && due && ticket && deadline && user?.pet}
  <div class="fixed inset-0 z-50 bg-black/45" transition:fade={{ duration: 200 }} {@attach portal}>
    {#await load() then { default: TicketUpdate }}
      <TicketUpdate
        name={user.display_name.split(' ')[0]}
        pet={user.pet}
        form={user.pet_form}
        {ticket}
        {deadline}
        onclose={close}
      />
    {/await}
  </div>
{/if}

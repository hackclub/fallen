<script module lang="ts">
  // Once answered it stays shut, even before the server's answer to that arrives.
  let done = false
</script>

<script lang="ts">
  import { onMount } from 'svelte'
  import { fade } from 'svelte/transition'
  import { router } from '@inertiajs/svelte'
  import { chunk } from '@/lib/chunks'
  import { shared } from '@/lib/shared.svelte'
  import { tour } from '@/lib/tour.svelte'
  import { flightCheck } from '@/routes'
  import type { Answer, Standing } from './FlightCheck.svelte'

  // Booked your flight yet?, over the dashboard after the rest of the setup (ApplicationController#setup_props). Where
  // they stand comes from the page (HomeController#flight_check), only while it's due. The dialog is imported only then.
  let { standing }: { standing?: Standing | null } = $props()

  const user = $derived(shared().auth.user)
  const due = $derived(shared().setup?.step === 'flight_check')
  let open = $state(false)

  onMount(() => {
    open = !done && due && !!standing && !!user?.pet && !tour.open
  })

  const load = () => chunk(import('./FlightCheck.svelte'))
  // The scene's own exit runs for 0.25s; let it finish before the overlay fades.
  const SCENE_EXIT_MS = 250

  function close(answer: Answer) {
    done = true
    router.post(
      flightCheck(),
      { ...answer },
      { preserveScroll: true, preserveState: true, only: ['setup', 'flight_check', 'flash'] },
    )
    setTimeout(() => (open = false), SCENE_EXIT_MS)
  }

  function portal(node: HTMLElement) {
    document.body.appendChild(node)
    return () => node.remove()
  }
</script>

{#if open && due && standing && user?.pet}
  <div class="fixed inset-0 z-50 bg-black/45" transition:fade={{ duration: 200 }} {@attach portal}>
    {#await load() then { default: FlightCheck }}
      <FlightCheck
        name={user.display_name.split(' ')[0]}
        pet={user.pet}
        form={user.pet_form}
        {standing}
        onclose={close}
      />
    {/await}
  </div>
{/if}

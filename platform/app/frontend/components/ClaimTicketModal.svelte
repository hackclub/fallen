<script lang="ts">
  import { router } from '@inertiajs/svelte'
  import Modal from '@/components/Modal.svelte'
  import { formatCount } from '@/lib/format'
  import { shared } from '@/lib/shared.svelte'
  import { ticketClaim } from '@/routes'

  // Claiming a ticket to Shenzhen (TicketClaimsController). Short of `finish` they promise to earn the rest by
  // `qualifyBy`, and without an approved build (`built`) to build and submit what they designed; either way they sign
  // by typing their email, which the server checks again (TicketClaim.claim!).
  let {
    xp,
    approved,
    finish,
    built,
    granted = false,
    qualifyBy,
    onClose,
  }: {
    xp: number
    approved: number
    finish: number
    built: boolean
    granted?: boolean
    qualifyBy: string
    onClose: () => void
  } = $props()

  const email = $derived(shared().auth.user?.email ?? '')
  const owed = $derived(Math.max(finish - approved, 0))
  const promising = $derived(owed > 0 || !built)
  const by = $derived(
    new Intl.DateTimeFormat(undefined, {
      month: 'long',
      day: 'numeric',
      timeZone: 'America/New_York',
    }).format(new Date(`${qualifyBy}T12:00:00-05:00`)),
  )

  let signature = $state('')
  let claiming = $state(false)
  let error = $state<string>()
  const signed = $derived(!promising || signature.trim().toLowerCase() === email.toLowerCase())

  function claim(event: SubmitEvent) {
    event.preventDefault()
    if (!signed) return
    error = undefined
    claiming = true
    router.post(
      ticketClaim(),
      { signature: promising ? signature : null },
      {
        preserveScroll: true,
        onSuccess: onClose,
        onError: (errors: Record<string, string>) =>
          (error = errors.signature ?? 'Your ticket could not be claimed.'),
        onFinish: () => (claiming = false),
      },
    )
  }
</script>

<svelte:window onkeydown={(event) => event.key === 'Escape' && onClose()} />

<Modal titleId="claim-ticket-title" title="Claim your ticket" {onClose} class="max-w-lg">
  <form class="px-5 pt-2 pb-6 font-outfit text-ink md:px-9 md:pb-8" onsubmit={claim}>
    {#if promising}
      <p class="text-[15px] leading-relaxed">
        {#if granted}
          The Fallen team has made an exception for you: you can claim your Fallen ticket now!
        {:else}
          You've reached your qualification with <strong>{formatCount(xp)} XP</strong>! You can now claim your
          Fallen ticket.
        {/if}
        {#if owed > 0 && xp < finish && !granted}
          We're making an exception to let you come before the full {formatCount(finish)} XP, trusting that you'll
          finish it afterwards!
        {/if}
      </p>

      <div class="mt-4 rounded-2xl border-2 border-ink/10 bg-white/60 px-4 py-3">
        <p class="text-sm font-semibold">By claiming now, you promise to:</p>
        <ul class="mt-2 list-disc space-y-1.5 pl-5 text-sm leading-relaxed">
          {#if owed > 0 && xp >= finish}
            <li>
              get the rest of your XP approved, up to <strong>{formatCount(finish)}</strong>, by
              <strong>{by}</strong>
            </li>
          {:else if owed > 0}
            <li>
              earn the remaining <strong>{formatCount(owed)} approved XP</strong> by <strong>{by}</strong>, by
              journaling and getting your work approved like before
            </li>
          {/if}
          {#if !built}
            <li>build and submit the projects you've designed fully</li>
          {/if}
        </ul>
      </div>

      <label class="mt-5 block">
        <span class="text-sm font-semibold">Type your email to sign</span>
        <span class="block text-xs text-ink-soft">{email}</span>
        <input
          type="email"
          autocomplete="off"
          spellcheck="false"
          bind:value={signature}
          placeholder={email}
          class="mt-2 w-full rounded-xl border-2 border-ink/15 bg-white px-3 py-2 text-base text-ink focus:border-ink/40 focus:outline-none"
        />
      </label>
    {:else}
      <p class="text-[15px] leading-relaxed">
        You have <strong>{formatCount(approved)} approved XP</strong> and an approved build. Your place in Shenzhen
        is yours: claim it and staff will confirm it.
      </p>
    {/if}

    {#if error}
      <p class="mt-3 text-sm text-red-700">{error}</p>
    {/if}

    <div class="mt-6 flex flex-wrap items-center justify-end gap-3">
      <button
        type="button"
        class="text-sm font-semibold text-ink-soft underline-offset-4 hover:underline"
        onclick={onClose}>Not yet</button
      >
      <button type="submit" class="game-btn game-btn-blue min-h-10 px-5" disabled={!signed || claiming}
        >{claiming ? 'Claiming...' : promising ? 'Sign and claim' : 'Claim my ticket'}</button
      >
    </div>
  </form>
</Modal>

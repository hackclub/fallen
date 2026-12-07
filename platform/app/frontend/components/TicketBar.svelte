<script lang="ts" module>
  // TicketLine#as_json, with their claim (TicketClaim#as_json), when the rest of `finish` is due if they claim short
  // of it, and where to verify their identity when Hack Club Auth hasn't yet (HomeController#ticket).
  export interface Ticket {
    approved: number
    waiting: number
    line: number
    start: number
    forgiven: number
    finish: number
    qualified: boolean
    approved_project: boolean
    // Staff let them qualify without the XP or a project (TicketGrant); the line is 0 and isn't drawn.
    granted: boolean
    claim: {
      status: 'pending' | 'approved' | 'rejected'
      owed_xp: number
      promised_build: boolean
      claimed_at: string
    } | null
    // Whether a build of theirs has been approved; claiming without one, they promise to build and submit it.
    built: boolean
    qualify_by: string
    verify_url: string | null
  }
</script>

<script lang="ts">
  // The top of the dashboard while the ticket_line flag is on: approved XP and XP waiting on review on the way to
  // `finish`, with a notch at the person's own line for qualifying, which a review that takes time off brings down.
  // Once they reach it, the button to claim their ticket (ClaimTicketModal), then where their claim stands.
  import ClaimTicketModal from '@/components/ClaimTicketModal.svelte'
  import { formatCount } from '@/lib/format'
  import { recheckVerification } from '@/lib/verification'

  let {
    ticket,
    lastWeek,
    deadline,
    daysLeft,
  }: { ticket: Ticket; lastWeek: number; deadline: string; daysLeft: number } = $props()

  // Verifying happens in another tab; coming back to this one asks Hack Club Auth again (HomeController#ticket).
  let rechecking = false
  async function backFromVerifying() {
    if (document.visibilityState !== 'visible' || !ticket.verify_url || rechecking) return
    rechecking = true
    try {
      await recheckVerification(['ticket'])
    } finally {
      rechecking = false
    }
  }

  const deadlineDay = $derived(
    new Intl.DateTimeFormat(undefined, {
      month: 'short',
      day: 'numeric',
      timeZone: 'America/New_York',
    }).format(new Date(deadline)),
  )

  const share = (xp: number) => Math.min(Math.max(xp / ticket.finish, 0), 1) * 100
  const approvedWidth = $derived(share(ticket.approved))
  const waitingWidth = $derived(share(ticket.approved + ticket.waiting) - approvedWidth)
  const linePosition = $derived(share(ticket.line))
  const toLine = $derived(Math.max(ticket.line - ticket.approved - ticket.waiting, 0))
  const toFinish = $derived(Math.max(ticket.finish - ticket.approved, 0))
  // Past `finish` already, the line to qualify (and any lowering of it) isn't shown: it's beside the point for them and
  // reads as unfair.
  const past = $derived(ticket.granted || ticket.approved + ticket.waiting >= ticket.finish)
  const qualifyBy = $derived(
    new Intl.DateTimeFormat(undefined, {
      month: 'short',
      day: 'numeric',
      timeZone: 'America/New_York',
    }).format(new Date(`${ticket.qualify_by}T12:00:00-05:00`)),
  )
  let claiming = $state(false)
</script>

<section class="glass setting-row font-outfit" aria-label="Your way to qualifying">
  <div class="w-full">
    <div class="flex flex-wrap items-end justify-between gap-x-4 gap-y-1">
      <p class="font-montserrat text-lg font-semibold tracking-[-0.02em] text-white">
        {#if ticket.claim?.status === 'approved'}
          You're going to Shenzhen!
        {:else if ticket.claim?.status === 'pending'}
          Ticket claimed!
        {:else if ticket.granted}
          You can come to Shenzhen!
        {:else if ticket.qualified}
          You've qualified for Shenzhen!
        {:else if toLine > 0}
          {formatCount(toLine)} XP to qualify
          <span class="ml-1 text-sm font-semibold text-cream/70 tabular-nums"
            >{formatCount(ticket.approved)} / {formatCount(ticket.line)}</span
          >
        {:else}
          Get a project approved to qualify
        {/if}
      </p>
      <p class="font-montserrat text-sm font-semibold text-cream/70">
        <span class="text-cream">+{formatCount(lastWeek)} XP</span> in the last 7 days ·
        {#if daysLeft > 0}
          <span class="text-saffron">{daysLeft}</span>
          {daysLeft === 1 ? 'day' : 'days'} left until {deadlineDay}
        {:else}
          {deadlineDay} has passed
        {/if}
      </p>
    </div>

    <div class={['relative', past ? 'mt-3' : 'mt-9']}>
      <div
        class:hidden={past}
        class="absolute bottom-full mb-2 -translate-x-1/2 text-center font-montserrat text-xs font-semibold whitespace-nowrap"
        style:left="{linePosition}%"
      >
        <span class={ticket.qualified ? 'text-saffron' : 'text-cream'}>Qualify</span>
        <span class="text-cream/60 tabular-nums">{formatCount(ticket.line)}</span>
      </div>
      <div
        class="flex h-3 overflow-hidden rounded-full bg-white/15"
        role="progressbar"
        aria-label="Approved XP toward {ticket.finish}"
        aria-valuenow={Math.min(ticket.approved, ticket.finish)}
        aria-valuemin={0}
        aria-valuemax={ticket.finish}
        aria-valuetext="{ticket.approved + ticket.waiting} XP, {ticket.approved} of it approved{past
          ? ''
          : `, ${ticket.line} to qualify`}"
      >
        <div
          class="h-full bg-saffron shadow-[0_0_12px_var(--color-saffron)] transition-[width] duration-700"
          style:width="{approvedWidth}%"
        ></div>
        <div class="in-review h-full transition-[width] duration-700" style:width="{waitingWidth}%"></div>
      </div>
      <div
        class={[
          'absolute -top-1 -bottom-1 w-0.5 -translate-x-1/2 rounded-full bg-cream',
          ticket.qualified && 'shadow-[0_0_8px_var(--color-cream)]',
        ]}
        class:hidden={past}
        style:left="{linePosition}%"
        aria-hidden="true"
      ></div>
    </div>

    <div class="mt-2 flex flex-wrap items-center justify-between gap-x-4 gap-y-1 text-xs text-sky-ice/70">
      <p class="flex flex-wrap items-center gap-x-4 gap-y-1">
        <span class="inline-flex items-center gap-1.5">
          <span class="size-2.5 rounded-full bg-saffron" aria-hidden="true"></span>
          {formatCount(ticket.approved)} approved
        </span>
        {#if ticket.waiting > 0}
          <span class="inline-flex items-center gap-1.5">
            <span class="in-review size-2.5 rounded-full" aria-hidden="true"></span>
            {formatCount(ticket.waiting)} not yet approved
          </span>
        {/if}
      </p>
      <span class="tabular-nums">{formatCount(ticket.finish)}</span>
    </div>

    <div class="mt-3 flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
      <div class="space-y-1 text-sm text-cream/70">
        {#if !ticket.qualified && !ticket.approved_project}
          <p>You also need an approved project to qualify.</p>
        {/if}
        {#if ticket.forgiven > 0 && !past}
          <p>
            Some of your project time was deflated in review to account for inflation, which is normal. Your
            line came down from {formatCount(ticket.start)} to {formatCount(ticket.line)} to make up for it.
          </p>
        {/if}
        {#if ticket.claim?.status === 'pending'}
          <p>Staff will confirm your ticket soon.</p>
        {:else if ticket.claim?.status === 'rejected'}
          <p>
            Your ticket claim wasn't approved. Reach out to the Fallen team on Slack if you think that's a
            mistake.
          </p>
        {/if}
        {#if ticket.claim && ticket.claim.status !== 'rejected' && toFinish > 0}
          <p>
            Keep going: {formatCount(toFinish)} more approved XP by {qualifyBy}, as you promised.
          </p>
        {:else if ticket.qualified && toFinish > 0}
          <p>
            Keep going: {formatCount(toFinish)} more approved XP to {formatCount(ticket.finish)}.
          </p>
        {/if}
      </div>
      {#if ticket.qualified && !ticket.claim}
        {#if ticket.verify_url}
          <a
            href={ticket.verify_url}
            target="_blank"
            rel="noopener"
            class="pill-cream h-11 shrink-0 text-base">Verify your identity to claim ↗</a
          >
        {:else}
          <button type="button" class="pill-cream h-11 shrink-0 text-base" onclick={() => (claiming = true)}
            >Claim your ticket</button
          >
        {/if}
      {/if}
    </div>
  </div>
</section>

<svelte:document onvisibilitychange={backFromVerifying} />

{#if claiming}
  <ClaimTicketModal
    xp={ticket.approved + ticket.waiting}
    approved={ticket.approved}
    finish={ticket.finish}
    built={ticket.built}
    granted={ticket.granted}
    qualifyBy={ticket.qualify_by}
    onClose={() => (claiming = false)}
  />
{/if}

<style>
  /* Striped, like a bar still filling in. */
  .in-review {
    background: repeating-linear-gradient(
      -45deg,
      rgb(249 175 63 / 0.55) 0 3px,
      rgb(249 175 63 / 0.2) 3px 6px
    );
  }
</style>

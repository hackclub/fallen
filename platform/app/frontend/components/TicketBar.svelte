<script lang="ts" module>
  // TicketLine#as_json.
  export interface Ticket {
    approved: number
    waiting: number
    line: number
    start: number
    forgiven: number
    finish: number
    qualified: boolean
  }
</script>

<script lang="ts">
  // The top of the dashboard while the ticket_line flag is on: approved XP and XP waiting on review on the way to
  // `finish`, with a notch at the person's own line for qualifying, which a review that takes time off brings down.
  import { formatCount } from '@/lib/format'

  let {
    ticket,
    lastWeek,
    deadline,
    daysLeft,
  }: { ticket: Ticket; lastWeek: number; deadline: string; daysLeft: number } = $props()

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
  const toLine = $derived(Math.max(ticket.line - ticket.approved, 0))
  const toFinish = $derived(Math.max(ticket.finish - ticket.approved, 0))
</script>

<section class="glass setting-row font-outfit" aria-label="Your way to qualifying">
  <div class="w-full">
    <div class="flex flex-wrap items-end justify-between gap-x-4 gap-y-1">
      <p class="font-montserrat text-lg font-semibold tracking-[-0.02em] text-white">
        {#if ticket.qualified}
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

    <div class="relative mt-9">
      <div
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
        aria-valuetext="{ticket.approved} approved XP, {ticket.line} to qualify"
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
            {formatCount(ticket.waiting)} in review
          </span>
        {/if}
      </p>
      <span class="tabular-nums">{formatCount(ticket.finish)}</span>
    </div>

    <div class="mt-3 space-y-1 text-sm text-cream/70">
      {#if ticket.waiting > 0 && !ticket.qualified}
        <p>XP in review counts once a reviewer approves your project.</p>
      {/if}
      {#if ticket.forgiven > 0}
        <p>
          A review took some time off, so your line came down from {formatCount(ticket.start)} to {formatCount(
            ticket.line,
          )}.
        </p>
      {/if}
      {#if ticket.qualified && toFinish > 0}
        <p>
          Keep going: {formatCount(toFinish)} more approved XP to {formatCount(ticket.finish)}. Past that,
          every XP is $1 for your trip.
        </p>
      {/if}
    </div>
  </div>
</section>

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

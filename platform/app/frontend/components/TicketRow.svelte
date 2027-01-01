<script lang="ts" module>
  // Someone's ticket claim (HomeController#ticket): the XP they promised when they made it, and their approved XP and
  // what isn't approved yet on the way to `finish`, due by `qualify_by`.
  export interface Ticket {
    status: 'pending' | 'approved' | 'rejected'
    owed_xp: number
    approved: number
    waiting: number
    finish: number
    qualify_by: string
  }
</script>

<script lang="ts">
  // The top of the dashboard for someone who claimed a ticket to the trip: where the claim stands and the approved XP
  // they still owe, with what they've logged that isn't approved yet; nothing once it's approved and they owe none.
  import SettingRow from '@/components/settings/SettingRow.svelte'
  import { formatCount } from '@/lib/format'

  let { ticket }: { ticket: Ticket } = $props()

  const TITLES = {
    pending: 'Ticket claimed!',
    approved: "You're going to Shenzhen!",
    rejected: "Your ticket claim wasn't approved",
  }

  const owed = $derived(ticket.status === 'rejected' ? 0 : Math.max(ticket.finish - ticket.approved, 0))
  const qualifyBy = $derived(
    new Intl.DateTimeFormat(undefined, {
      month: 'short',
      day: 'numeric',
      timeZone: 'America/New_York',
    }).format(new Date(`${ticket.qualify_by}T12:00:00-05:00`)),
  )
  const description = $derived(
    [
      ticket.status === 'pending' && 'Staff will confirm your ticket soon.',
      ticket.status === 'rejected' && "Reach out to the Fallen team on Slack if you think that's a mistake.",
      owed > 0 &&
        `Keep going: ${formatCount(owed)} more approved XP by ${qualifyBy}${ticket.owed_xp ? ', as you promised' : ''}.`,
      owed > 0 &&
        ticket.waiting > 0 &&
        `You've logged ${formatCount(ticket.waiting)} XP that isn't approved yet.`,
    ]
      .filter(Boolean)
      .join(' '),
  )
</script>

{#if ticket.status !== 'approved' || owed > 0}
  <section class="glass">
    <SettingRow title={TITLES[ticket.status]} {description} />
  </section>
{/if}

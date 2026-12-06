<script lang="ts">
  import DialogStage from '@/components/dialog/DialogStage.svelte'
  import type { DialogScript } from '@/components/dialog/types'
  import type { Ticket } from '@/components/TicketBar.svelte'
  import { petCharacter } from '@/components/welcome-back/WelcomeBack.svelte'

  // Their pet tells them the ticket rule changed: XP counts toward their line before it's approved, so it takes their
  // line in XP and one approved project. Then where that leaves them, by the deadline (DailyGoal::DEADLINE).
  let {
    name,
    pet,
    form,
    ticket,
    deadline,
    onclose,
  }: {
    name: string
    pet: string
    form: number
    ticket: Ticket
    deadline: string
    onclose: () => void
  } = $props()

  // svelte-ignore state_referenced_locally
  const { approved, waiting, line, qualified } = ticket
  const xp = approved + waiting
  const left = Math.max(line - xp, 0)

  // "Dec 9th, 11:59 PM", in Eastern like the deadline.
  // svelte-ignore state_referenced_locally
  const at = new Date(deadline)
  const day = Number(
    new Intl.DateTimeFormat('en-US', { day: 'numeric', timeZone: 'America/New_York' }).format(at),
  )
  const suffix =
    day % 10 === 1 && day !== 11
      ? 'st'
      : day % 10 === 2 && day !== 12
        ? 'nd'
        : day % 10 === 3 && day !== 13
          ? 'rd'
          : 'th'
  const by = `${new Intl.DateTimeFormat('en-US', { month: 'short', timeZone: 'America/New_York' }).format(at)} ${day}${suffix}, ${new Intl.DateTimeFormat('en-US', { hour: 'numeric', minute: '2-digit', timeZone: 'America/New_York' }).format(at)}`

  const STANDING = qualified
    ? 'So you’ve [wobble]already qualified[/wobble]!! You can claim your ticket from the top of your home page.'
    : !left
      ? 'You already have [count]{{xp}}[/count] XP, so you just need a [underline]project[/underline] approved by {{by}} ET!'
      : 'You’re at [count]{{xp}}[/count] XP, only {{left}} to go by {{by}} ET!'

  const SCRIPT: DialogScript = {
    start: 'hi',
    nodes: [
      { id: 'hi', speaker: 'pet', text: 'Hey {{name}}! Quick update on qualifying.', next: 'rule' },
      {
        id: 'rule',
        text: 'Your XP counts even before it’s approved! You need [wobble]{{line}} XP[/wobble] and one approved [underline]project[/underline].',
        next: 'standing',
      },
      { id: 'standing', text: STANDING, choices: [{ label: 'Got it!' }] },
    ],
  }
</script>

<DialogStage
  class="size-full"
  script={SCRIPT}
  characters={[petCharacter(pet, form)]}
  vars={{ name, xp, line, left, by }}
  bottom={24}
  onComplete={onclose}
/>

<script module lang="ts">
  // HomeController#flight_check (FlightCheck#props).
  export interface Standing {
    // All their XP, what reviews have approved of it, and their line to come (TicketLine): Evolution::ON_TRACK_XP
    // (`start`), less honest review cuts. With an approved design by on_track_by, reaching it is what it takes to come.
    xp: number
    approved: number
    line: number
    start: number
    // The XP still to log to reach the line, counting what's waiting on review.
    xp_left: number
    qualified: boolean
    // FlightCheck::DESIGNS: approved means signed off.
    design: 'approved' | 'waiting' | 'bumped' | 'returned' | 'rejected' | 'none'
    // DailyGoal::DEADLINE, and the last moment to send a design in for it to be reviewed by then.
    on_track_by: string
    submit_by: string
    review_hours: number
    // The final stage's XP, approved, still due by FlightCheck::QUALIFY_BY. No build needs approving.
    qualify_by: string
    qualifying_xp: number
  }

  // FlightCheck::ANSWERS.
  export interface Answer {
    answer: 'booked' | 'yes' | 'maybe' | 'no'
    bump?: boolean
  }
</script>

<script lang="ts">
  import DialogStage from '@/components/dialog/DialogStage.svelte'
  import type { DialogScript } from '@/components/dialog/types'
  import { petCharacter } from '@/components/welcome-back/WelcomeBack.svelte'

  // Their pet asks whether their travel to Shenzhen is booked: their line (750 XP, less honest review cuts) and an
  // approved project by Dec 9th is what it takes to come, and 1000 approved XP is still due by Jan 9th. Then where
  // they stand and, unless they're booked already, whether they're coming. Anyone booked, coming or thinking about it
  // hears what's next for their design: a bump to the front of the queue while it waits, or when to send it in.
  let {
    name,
    pet,
    form,
    standing,
    onclose,
  }: {
    name: string
    pet: string
    form: number
    standing: Standing
    onclose: (answer: Answer) => void
  } = $props()

  // svelte-ignore state_referenced_locally
  const {
    xp,
    approved,
    line,
    start,
    xp_left,
    qualified,
    design,
    on_track_by,
    submit_by,
    review_hours,
    qualify_by,
    qualifying_xp,
  } = standing

  // "Dec 9th", "Jan 9th", read on New York's calendar like the deadline.
  function dayOf(iso: string) {
    const parts = new Intl.DateTimeFormat('en-US', {
      month: 'short',
      day: 'numeric',
      timeZone: 'America/New_York',
    }).formatToParts(new Date(iso.length === 10 ? `${iso}T12:00:00-05:00` : iso))
    const month = parts.find((p) => p.type === 'month')!.value
    const day = Number(parts.find((p) => p.type === 'day')!.value)
    const suffix =
      day % 10 === 1 && day !== 11
        ? 'st'
        : day % 10 === 2 && day !== 12
          ? 'nd'
          : day % 10 === 3 && day !== 13
            ? 'rd'
            : 'th'
    return `${month} ${day}${suffix}`
  }
  // "Dec 9th, 11:59 PM", in Eastern.
  const moment = (iso: string) => `${dayOf(iso)}, ${time.format(new Date(iso))}`
  const time = new Intl.DateTimeFormat('en-US', {
    hour: 'numeric',
    minute: '2-digit',
    timeZone: 'America/New_York',
  })
  // Everyone asked is close (FlightCheck::MIN_XP): qualified to come, the XP waiting on a design, or a little short.
  const STANDING = qualified
    ? 'You have [count]{{xp}}[/count] XP and an approved [underline]project[/underline], so you’ve [wobble]already qualified[/wobble]!!'
    : !xp_left
      ? 'You already have [count]{{xp}}[/count] XP! Just get your [underline]design[/underline] approved by {{by}} ET!!'
      : 'You’re at [count]{{xp}}[/count] XP, only {{left}} to go by {{by}} ET, so you’re [wobble]on track[/wobble]!!'
  // Past the final stage's XP already, the lower line is beside the point (and feels unfair to hear about), so the pet
  // leaves it and the deflation out.
  const past = xp >= qualifying_xp
  // A review that took time off for honest reasons brought their line down, so the pet says where it is now.
  const lowered = line < start && !past
  const answer: Answer = { answer: 'no' }
  const pick = (value: Answer['answer']) => () => (answer.answer = value)

  const DESIGN_NEXT: Record<Standing['design'], string | undefined> = {
    approved: 'bye',
    waiting: 'bump',
    bumped: 'already-bumped',
    returned: 'returned',
    rejected: 'rejected',
    none: 'submit',
  }
  const booked = () => answer.answer === 'booked'
  const afterFull = () => (booked() ? DESIGN_NEXT[design] : 'coming')

  const SCRIPT: DialogScript = {
    start: 'booked',
    nodes: [
      {
        id: 'booked',
        speaker: 'pet',
        text: 'Hey {{name}}! If you’re planning to attend Fallen, is your travel to China booked yet?',
        choices: [
          { label: 'Yes!', next: 'awesome', onSelect: pick('booked') },
          { label: 'Not yet', next: 'okay' },
        ],
      },
      {
        id: 'awesome',
        text: '[wobble]Awesome!![/wobble] See you in China!',
        next: past ? 'standing' : 'heads-up',
      },
      {
        id: 'heads-up',
        text: 'Just so you know… [wobble]{{goal}} XP[/wobble] and an approved [underline]design[/underline] is the new qualification!',
        next: 'bang',
      },
      {
        id: 'okay',
        text: past
          ? 'That’s okay! There’s still time to book.'
          : 'That’s okay! But… did you know [wobble]{{goal}} XP[/wobble] and an approved [underline]design[/underline] is the new qualification?',
        next: past ? 'standing' : 'bang',
      },
      {
        id: 'bang',
        // Six bursts that wobble and shake in turn, split so the bubble can wrap them.
        text: '[wobble]!!!!!!![/wobble] [shake]!!!!!!![/shake] [wobble]!!!!!!![/wobble] [shake]!!!!!!![/shake] [wobble]!!!!!!![/wobble] [shake]!!!!!!![/shake]',
        next: lowered ? 'lowered' : 'standing',
      },
      {
        id: 'lowered',
        text: 'Some of your project time got deflated in review for inflation, which is totally normal, so your line came down to [wobble]{{line}} XP[/wobble]!',
        next: 'standing',
      },
      // Past the final stage's XP with all of it approved, there's nothing left to say about it.
      {
        id: 'standing',
        text: STANDING,
        next: () => (past && approved >= qualifying_xp ? afterFull() : 'full'),
      },
      {
        id: 'full',
        text: past
          ? 'Just make sure [underline]{{qualifying_xp}} XP of it is approved[/underline] by {{qualify_by}}!'
          : '{{line}} XP gets you to China, but you’ll still need [underline]{{qualifying_xp}} approved XP[/underline] by {{qualify_by}}!',
        // Booked already: straight on to their design.
        next: afterFull,
      },
      {
        id: 'coming',
        text: 'So… see you in China?',
        choices: [
          { label: 'Yes!', next: 'yay', onSelect: pick('yes') },
          { label: 'Maybe', next: 'maybe', onSelect: pick('maybe') },
          { label: 'No', next: 'no', onSelect: pick('no') },
        ],
      },
      { id: 'yay', text: '[wobble]YAY!![/wobble] see you there!', next: DESIGN_NEXT[design] },
      { id: 'maybe', text: 'Okay! There’s still time to make up your mind.', next: DESIGN_NEXT[design] },
      { id: 'no', text: 'Okay, thanks for letting me know!', next: 'bye' },
      {
        id: 'bump',
        text: 'Since your design is still waiting for review, do you want me to bump it so a reviewer gets to it sooner?',
        choices: [
          { label: 'Bump!', next: 'bumped', onSelect: () => (answer.bump = true) },
          { label: 'No need', next: 'bye' },
        ],
      },
      {
        id: 'bumped',
        text: '[shake]Bumped![/shake] It’s at the front of the review queue now.',
        next: 'bye',
      },
      {
        id: 'already-bumped',
        text: 'Your design’s already bumped to the front of the review queue!',
        next: 'bye',
      },
      {
        id: 'submit',
        text: 'No design yet? Submit it by {{submit_by}} ET and we’ll review it within {{hours}} hours!',
        next: 'bye',
      },
      {
        id: 'returned',
        text: 'Your design came back with changes! Resubmit by {{submit_by}} ET and we’ll review it in time.',
        next: 'bye',
      },
      {
        id: 'rejected',
        text: 'Your last design was rejected, so you’ll need a new one approved by {{by}} ET.',
        next: 'bye',
      },
      { id: 'bye', text: '[wobble]byeee!!!!!![/wobble]', choices: [{ label: 'Bye!' }] },
    ],
  }
</script>

<DialogStage
  class="size-full"
  script={SCRIPT}
  characters={[petCharacter(pet, form)]}
  vars={{
    name,
    xp,
    approved,
    line,
    goal: start,
    left: xp_left,
    hours: review_hours,
    by: moment(on_track_by),
    submit_by: moment(submit_by),
    qualifying_xp,
    qualify_by: dayOf(qualify_by),
  }}
  bottom={24}
  onComplete={() => onclose(answer)}
/>

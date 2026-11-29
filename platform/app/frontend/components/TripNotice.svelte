<script lang="ts">
  import { router } from '@inertiajs/svelte'
  import HoldButton from '@/components/HoldButton.svelte'
  import Modal from '@/components/Modal.svelte'
  import { shared } from '@/lib/shared.svelte'
  import { tour } from '@/lib/tour.svelte'
  import { tripNotice, visa } from '@/routes'

  // The parent calls, flights and visas, from staff's email before the Shenzhen trip. It sits over every page until
  // it has been read and held through (ApplicationController#setup_props), and has no close button.
  const GUIDE =
    'https://docs.google.com/document/d/1WEXRiaCjLzIuavrBKI0o0zDhT_4RyVFTlA8qm39ZcGY/edit?usp=sharing'
  const VISA_LETTER = 'https://forms.hackclub.com/fallen-visa'
  const ONE_ON_ONE = 'https://hack.af/katie-sue'
  // Tuesday 8:00 PM and Wednesday 11:00 AM Eastern. Each drops off an hour after it starts.
  const CALLS = [
    { at: '2026-12-02T01:00:00Z', rsvp: 'https://luma.com/ajib935c' },
    { at: '2026-12-02T16:00:00Z', rsvp: 'https://luma.com/h823010e' },
  ]
  const CALL_LENGTH_MS = 60 * 60 * 1000

  const due = $derived(shared().setup?.step === 'trip_notice' && !tour.open)
  const calls = CALLS.map((call) => ({ ...call, at: new Date(call.at) })).filter(
    (call) => call.at.getTime() + CALL_LENGTH_MS > Date.now(),
  )
  const day = new Intl.DateTimeFormat(undefined, { weekday: 'short', month: 'short', day: 'numeric' })
  const time = new Intl.DateTimeFormat(undefined, {
    hour: 'numeric',
    minute: '2-digit',
    timeZoneName: 'short',
  })

  let sent = $state(false)

  function confirm() {
    sent = true
    router.post(tripNotice(), {}, { preserveScroll: true, preserveState: true, only: ['setup', 'flash'] })
  }

  function portal(node: HTMLElement) {
    document.body.appendChild(node)
    return () => node.remove()
  }
</script>

{#snippet step(n: number, color: string, title: string)}
  <div class="flex items-center gap-3">
    <span
      class="grid size-8 shrink-0 place-items-center rounded-full pt-0.5 jua text-lg text-white"
      style:background={color}
      style:box-shadow="0 3px 0 color-mix(in srgb, {color} 70%, black)">{n}</span
    >
    <h3 class="jua text-xl text-ink">{title}</h3>
  </div>
{/snippet}

{#snippet out(href: string, label: string)}
  <a
    {href}
    target="_blank"
    rel="noopener"
    class="underline decoration-ink/30 underline-offset-2 hover:decoration-ink">{label}</a
  >
{/snippet}

{#if due && !sent}
  <div class="contents" {@attach portal}>
    <Modal titleId="trip-notice-title" title="Before Shenzhen" class="max-w-xl">
      <div
        class="max-h-[calc(100dvh-7rem)] overflow-y-auto overscroll-contain px-5 pt-3 pb-6 font-outfit text-[15px] text-ink md:px-9 md:pb-8"
      >
        <p class="text-center text-balance">
          Coming to Fallen in Shenzhen, Dec 11 to 14? Read this with your parent or guardian.
        </p>

        <a
          href={GUIDE}
          target="_blank"
          rel="noopener"
          class="group mt-5 flex items-center gap-4 rounded-2xl bg-white p-4 shadow-[0_4px_0_var(--color-paper-rim)] transition-transform hover:-translate-y-0.5"
        >
          <span class="grid size-12 shrink-0 place-items-center rounded-xl bg-[#ff427d]/10 text-[#ff427d]">
            <svg viewBox="0 0 24 24" class="size-6" fill="none" stroke="currentColor" stroke-width="2">
              <path
                d="M4 5.5A1.5 1.5 0 0 1 5.5 4H10a2 2 0 0 1 2 2v14a2 2 0 0 0-2-2H4z"
                stroke-linejoin="round"
              />
              <path
                d="M20 5.5A1.5 1.5 0 0 0 18.5 4H14a2 2 0 0 0-2 2v14a2 2 0 0 1 2-2h6z"
                stroke-linejoin="round"
              />
            </svg>
          </span>
          <span class="min-w-0 flex-1">
            <span class="block jua text-lg leading-tight">The Parent Guide</span>
            <span class="block text-sm text-ink-soft"
              >You and your parent or guardian should both read it.</span
            >
          </span>
          <svg
            viewBox="0 0 12 12"
            class="size-3.5 shrink-0 text-ink-soft transition-transform group-hover:translate-x-0.5"
            fill="none"
            stroke="currentColor"
            stroke-width="2"
          >
            <path d="M4.5 2.5L8 6l-3.5 3.5" stroke-linecap="round" stroke-linejoin="round" />
          </svg>
        </a>

        <ol class="mt-7 space-y-7">
          <li>
            {@render step(1, '#ff427d', 'Parent calls')}
            <p class="mt-2">
              Your parent or guardian should join one info session this week, on safety, travel and logistics.
            </p>
            {#if calls.length}
              <div class="mt-3 grid gap-2 sm:grid-cols-2">
                {#each calls as call (call.rsvp)}
                  <a
                    href={call.rsvp}
                    target="_blank"
                    rel="noopener"
                    class="flex items-center justify-between gap-3 rounded-xl bg-paper-well px-4 py-3 ring-2 ring-paper-rim transition hover:ring-[#ff427d]/50"
                  >
                    <span>
                      <span class="block jua text-base leading-tight">{day.format(call.at)}</span>
                      <span class="block text-sm text-ink-soft">{time.format(call.at)}</span>
                    </span>
                    <span class="jua text-sm text-[#ff427d]">RSVP</span>
                  </a>
                {/each}
              </div>
            {/if}
            <p class="mt-3 text-sm text-ink-soft">
              Want to talk it through? {@render out(ONE_ON_ONE, 'Book a one-on-one call with Katie Sue')}.
            </p>
          </li>

          <li>
            {@render step(2, '#1cb0f6', 'Flights')}
            <p class="mt-2">
              Only book once you're sure you'll qualify: 1000 XP and a working project by Dec 9. Book early,
              before prices rise, but we can't reimburse a flight if you don't qualify.
            </p>
            <div class="mt-3 grid grid-cols-2 gap-2 text-center">
              <div class="rounded-xl bg-paper-well px-3 py-3 ring-2 ring-paper-rim">
                <span class="block text-xs tracking-wide text-ink-soft uppercase">Arrive before</span>
                <span class="block jua text-base">11:00 AM, Dec 11</span>
              </div>
              <div class="rounded-xl bg-paper-well px-3 py-3 ring-2 ring-paper-rim">
                <span class="block text-xs tracking-wide text-ink-soft uppercase">Leave after</span>
                <span class="block jua text-base">7:00 PM, Dec 14</span>
              </div>
            </div>
            <p class="mt-3 text-sm text-ink-soft">
              Staff will be at HKG and SZX to help you get to the event. Every XP past 1000 is $1 toward
              travel, and you can keep earning it until April 10, 2027.
            </p>
          </li>

          <li>
            {@render step(3, '#f9af3f', 'Visas')}
            <p class="mt-2">
              If your country needs a visa invitation letter, apply now. Signing takes about 7 business days.
            </p>
            <a
              href={VISA_LETTER}
              target="_blank"
              rel="noopener"
              class="game-btn game-btn-blue mt-3 w-full text-base sm:w-auto">Apply for a visa letter</a
            >
            <p class="mt-3 text-sm text-ink-soft">
              With a letter, apply for an F visa (study tour). Without one, or staying longer than two weeks,
              apply for an L visa. Check what your consulate asks for, and {@render out(
                visa().url,
                'whether you need a visa at all',
              )}.
            </p>
          </li>
        </ol>

        <div class="mt-8 border-t-2 border-dashed border-paper-rim pt-6 text-center">
          <p class="text-sm text-balance text-ink-soft">
            Not coming to China? You can still design a project, earn funding to build it, and get prizes in
            the shop.
          </p>
          <div class="mt-5 flex justify-center">
            <HoldButton label="I've read this" done="Thanks!" seconds={1.5} onconfirm={confirm} game />
          </div>
        </div>
      </div>
    </Modal>
  </div>
{/if}

<style>
  /* The popups' Jua, loaded by Modal.svelte through components/dialog/dialog.css. */
  .jua {
    font-family: 'Jua', ui-sans-serif, system-ui, sans-serif;
    font-synthesis: none;
  }
</style>

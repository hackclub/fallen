import { page, router } from '@inertiajs/svelte'
import { SvelteMap } from 'svelte/reactivity'
import { toast } from '@/lib/toasts'
import { money } from '@/lib/submission'
import type { AdminGrantPayout } from '@/types'

// Sends and HCB checks pressed on /admin/grants that the job hasn't settled yet. The job runs in the background, so
// the row shows them as under way at once and the page checks back until the payout changes, then says how it went.
type Kind = 'send' | 'check'
type Pending = {
  kind: Kind
  url: string
  status: AdminGrantPayout['status']
  error: string | null
  at: number
  label: string
}

export const inFlight = new SvelteMap<string, Pending>()

// What the table and the totals are made of: reloading just these keeps the table in place instead of re-deferring it.
const ONLY = ['payouts', 'pagy', 'totals']
const GIVE_UP_MS = 60_000

export function start(kind: Kind, payout: AdminGrantPayout, url: string) {
  inFlight.set(payout.id, {
    kind,
    url: page.url,
    status: payout.status,
    error: payout.error,
    at: Date.now(),
    label: `${money(payout.amount_cents)} to ${payout.recipient.name}`,
  })
  router.post(url, {}, { preserveScroll: true, only: ONLY, onError: () => inFlight.delete(payout.id) })
}

export function poll() {
  if ([...inFlight.values()].some((was) => was.url === page.url)) router.reload({ only: ONLY })
}

// Called with each new list of payouts: anything that moved since it was pressed is done.
export function settle(payouts: AdminGrantPayout[]) {
  const byId = new Map(payouts.map((p) => [p.id, p]))
  for (const [id, was] of inFlight) {
    // A list from another tab or page says nothing about it.
    if (page.url !== was.url) continue
    const now = byId.get(id)
    // The To send tab drops a payout once it's sent.
    if (!now || now.status === 'sent') {
      toast.success(`Sent ${was.label}`)
    } else if (now.status === 'failed' && (was.status !== 'failed' || now.error !== was.error)) {
      toast.error(`Couldn't send ${was.label}`, { description: now.error ?? undefined, duration: 7000 })
    } else if (now.status === 'pending' && was.kind === 'check') {
      toast(`HCB doesn't have ${was.label}, so it's back to unsent`)
    } else if (now.status === 'pending' && now.error && now.error !== was.error) {
      toast.error(`Couldn't send ${was.label}`, { description: now.error, duration: 7000 })
    } else if (Date.now() - was.at > GIVE_UP_MS) {
      toast(`Still waiting on HCB for ${was.label}`, { description: 'Check back in a few minutes.' })
    } else {
      continue
    }
    inFlight.delete(id)
  }
}

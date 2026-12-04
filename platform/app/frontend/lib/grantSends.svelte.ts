import { page, router } from '@inertiajs/svelte'
import { SvelteMap } from 'svelte/reactivity'
import { toast } from '@/lib/toasts'
import { money } from '@/lib/submission'
import { checkAdminGrant, sendAllAdminGrants, sendNowAdminGrant } from '@/routes'
import type { AdminGrantPayout } from '@/types'

// Sends and checks pressed on /admin/grants that the job hasn't settled yet. The job runs in the background, so the
// row shows them as under way at once and the page checks back until the payout changes, then says how it went.
type Kind = 'send' | 'check'
type Pending = {
  kind: Kind
  url: string
  status: AdminGrantPayout['status']
  error: string | null
  at: number
  cents: number
  name: string
}

export const inFlight = new SvelteMap<string, Pending>()

// What the table and the totals are made of: reloading just these keeps everything else in place.
const ONLY = ['payouts', 'pagy', 'totals']
const GIVE_UP_MS = 90_000

function track(kind: Kind, payout: AdminGrantPayout) {
  inFlight.set(payout.id, {
    kind,
    url: page.url,
    status: payout.status,
    error: payout.error,
    at: Date.now(),
    cents: payout.amount_cents,
    name: payout.recipient.name,
  })
}

const post = (url: string, data: Record<string, string[]>, ids: string[]) =>
  router.post(url, data, {
    preserveScroll: true,
    only: ONLY,
    onError: () => ids.forEach((id) => inFlight.delete(id)),
  })

export function send(payouts: AdminGrantPayout[]) {
  payouts.forEach((payout) => track('send', payout))
  const ids = payouts.map((p) => p.id)
  if (payouts.length === 1) post(sendNowAdminGrant(ids[0]).url, {}, ids)
  else post(sendAllAdminGrants().url, { ids }, ids)
}

export function check(payout: AdminGrantPayout) {
  track('check', payout)
  post(checkAdminGrant(payout.id).url, {}, [payout.id])
}

export function poll() {
  if ([...inFlight.values()].some((was) => was.url === page.url)) router.reload({ only: ONLY })
}

let landed: Pending[] = []

const total = (list: Pending[]) => money(list.reduce((sum, p) => sum + p.cents, 0))

// Called with each new list of payouts: anything that moved since it was pressed is done. A batch that lands
// together gets one toast, not one per person.
export function settle(payouts: AdminGrantPayout[]) {
  const byId = new Map(payouts.map((p) => [p.id, p]))
  const sent: Pending[] = []
  for (const [id, was] of inFlight) {
    // A list from another tab or page says nothing about it.
    if (page.url !== was.url) continue
    const now = byId.get(id)
    const changedError = now?.error && now.error !== was.error
    // The To send tab drops a payout once it's sent.
    if (!now || now.status === 'sent') {
      sent.push(was)
    } else if ((now.status === 'failed' || now.status === 'pending') && changedError) {
      toast.error(`${money(was.cents)} to ${was.name} didn't go through`, {
        description: now.error ?? undefined,
        duration: 8000,
      })
    } else if (now.status === 'pending' && was.kind === 'check') {
      toast(`HCB never got ${money(was.cents)} to ${was.name}. It's back in the queue.`)
    } else if (Date.now() - was.at > GIVE_UP_MS) {
      toast(`Still waiting on HCB for ${money(was.cents)} to ${was.name}`)
    } else {
      continue
    }
    inFlight.delete(id)
  }
  if (!sent.length) return
  landed.push(...sent)
  // One toast that counts up as a batch lands, under an id so each poll updates it in place.
  const message =
    landed.length === 1
      ? `Sent ${money(landed[0].cents)} to ${landed[0].name}`
      : `Sent ${total(landed)} to ${landed.length} people`
  toast.success(message, { id: 'grant-sends' })
  if (!inFlight.size) landed = []
}

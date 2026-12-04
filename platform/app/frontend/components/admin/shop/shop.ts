// Labels and colours the shop's admin pages share.
export const CATEGORY_LABELS: Record<string, string> = { general: 'Item', event: 'Event', travel: 'Travel' }

export const STATUS_LABELS: Record<string, string> = {
  pending: 'To send',
  sent: 'Sent',
  cancelled: 'Cancelled',
  dropped: 'Dropped',
}

export const daysSince = (iso: string) => Math.floor((Date.now() - new Date(iso).getTime()) / 86_400_000)

// How long an order has waited: grey, amber from 3 days, orange from a week.
export function agePill(iso: string) {
  const days = daysSince(iso)
  const label = days === 0 ? 'today' : days === 1 ? '1 day' : `${days} days`
  const tone =
    days >= 7
      ? 'bg-orange-500 text-white'
      : days >= 3
        ? 'bg-amber-400/90 text-amber-950'
        : 'bg-muted text-muted-foreground'
  return { days, label, tone, late: days >= 7 }
}

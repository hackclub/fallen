import type { ShopItem } from '@/types'

// What ShopWallet sends: the person's XP and balance (ShopBalance). Null when they aren't signed in with Hack Club Auth.
export interface Wallet {
  xp: number
  qualifying_xp: number
  to_go: number
  balance: number
  spent: number
  funding: number
  approved_xp: number
  // Journal XP no approved design or build covers yet, which isn't in the balance until one does.
  waiting_xp: number
  event_min_approved_xp: number
  event_unlocked: boolean
}

// ShopOrder::MAX_QUANTITY
export const MAX_QUANTITY = 20

// Why they can't buy `quantity` of `item`, worded like ShopBalance#refusal so the button agrees with the server.
export function refusal(item: ShopItem, wallet: Wallet, quantity = 1, flights = false): string | null {
  const cost = item.price * quantity
  if (item.category === 'event') {
    if (!wallet.event_unlocked)
      return `Needs ${wallet.event_min_approved_xp - wallet.approved_xp + 1} more approved XP`
    if (!flights) return "Tick that you're coming to the event"
  } else if (wallet.balance < cost) {
    return `You need ${cost - wallet.balance} more approved XP`
  }
  return null
}

export type Tone = 'ok' | 'locked' | 'out' | 'trip'

// The short line a card shows about whether they can get it.
export function standing(item: ShopItem, wallet: Wallet | null): { label: string; tone: Tone } | null {
  if (item.stock === 0) return { label: 'Sold out', tone: 'out' }
  if (!wallet) return null
  if (item.category === 'event') {
    return wallet.event_unlocked
      ? { label: 'For people coming', tone: 'trip' }
      : { label: `Over ${wallet.event_min_approved_xp} approved XP`, tone: 'locked' }
  }
  return wallet.balance >= item.price
    ? { label: 'You can get it', tone: 'ok' }
    : { label: `${item.price - wallet.balance} approved XP to go`, tone: 'locked' }
}

export const toneClass: Record<Tone, string> = {
  ok: 'bg-mint text-dark-purple',
  locked: 'bg-white/10 text-sky-ice/80',
  out: 'bg-hc-red/90 text-white',
  trip: 'bg-parchment text-dark-purple',
}

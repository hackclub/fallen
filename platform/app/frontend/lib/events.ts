// This week's community calls, as posted in Slack. Replace the list each week. Times are written in Eastern (-05:00
// is EST, November to March; use -04:00 for EDT) and shown to each person in their own timezone.
export interface CommunityEvent {
  start: string
  end: string
  title: string
  host?: string
  note?: string
}

// Whether the calendar (WeeklyEvents) is on the home page. Hidden while there are no events to list.
export const SHOW_EVENTS = false

export const events: CommunityEvent[] = [
  { start: '2026-11-30T18:00-05:00', end: '2026-11-30T19:30-05:00', title: 'Game sesh', host: 'Qweezi' },
  { start: '2026-11-30T22:00-05:00', end: '2026-11-30T23:00-05:00', title: 'Review lock in', host: 'sophia' },
  { start: '2026-12-01T12:00-05:00', end: '2026-12-01T13:30-05:00', title: 'Game sesh', host: 'Ayush' },
  { start: '2026-12-02T12:00-05:00', end: '2026-12-02T13:30-05:00', title: 'Yap time', host: 'Ayush' },
  {
    start: '2026-12-03T17:00-05:00',
    end: '2026-12-03T22:00-05:00',
    title: 'Hardware help',
    host: 'santiagocuenta112az',
  },
  { start: '2026-12-04T21:00-05:00', end: '2026-12-04T22:30-05:00', title: 'Yap time', host: 'Qweezi' },
  { start: '2026-12-05T12:00-05:00', end: '2026-12-05T13:30-05:00', title: 'Hardware help', host: 'DS010' },
  { start: '2026-12-05T23:00-05:00', end: '2026-12-06T00:00-05:00', title: 'Game sesh', host: 'Qweezi' },
  { start: '2026-12-06T12:00-05:00', end: '2026-12-06T13:30-05:00', title: 'Hardware help' },
  { start: '2026-12-06T21:00-05:00', end: '2026-12-06T22:00-05:00', title: 'Game sesh', host: 'arsh' },
]

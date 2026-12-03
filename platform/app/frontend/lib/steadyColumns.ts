// Pins a table's columns at the widths they settle at, so new rows (a search, a poll, a time that grew from "9s ago"
// to "10s ago") don't lay the columns out again and slide them across. Only when something no longer fits its
// column does the table lay out afresh, once, and pin the new widths. A window resize starts over the same way.
export function steadyColumns(table: HTMLTableElement) {
  const heads = () => [...table.querySelectorAll<HTMLElement>(':scope > thead > tr:first-child > th')]
  const cells = () =>
    table.querySelectorAll<HTMLElement>(':scope > thead > tr > th, :scope > tbody > tr > td')

  const pin = () => {
    table.style.tableLayout = ''
    for (const th of heads()) th.style.width = ''
    const widths = heads().map((th) => th.getBoundingClientRect().width)
    heads().forEach((th, i) => (th.style.width = `${widths[i]}px`))
    table.style.tableLayout = 'fixed'
  }
  const overflowing = () => [...cells()].some((cell) => cell.scrollWidth > cell.clientWidth + 1)

  pin()
  // Text laid out in the fallback font is narrower or wider than in Geist
  document.fonts?.ready.then(pin)

  // Runs before the next paint, so content that no longer fits is never drawn spilling into the next column
  const rows = new MutationObserver(() => {
    if (overflowing()) pin()
  })
  rows.observe(table, { childList: true, subtree: true, characterData: true })

  let viewport = window.innerWidth
  const resize = () => {
    if (window.innerWidth === viewport) return
    viewport = window.innerWidth
    pin()
  }
  window.addEventListener('resize', resize)

  return () => {
    rows.disconnect()
    window.removeEventListener('resize', resize)
  }
}

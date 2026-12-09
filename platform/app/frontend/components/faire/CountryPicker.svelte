<script lang="ts">
  import { Command, Popover } from 'bits-ui'
  import { COUNTRIES, countryName, flag } from '@/lib/faire'

  // Where a maker is from, on the /faire editor's byline: the country reads as part of the sentence, and a click opens
  // a list to search by name (English or Chinese) or code, with the arrow keys and Enter. It's in English: the makers
  // don't read Chinese.
  let { value = $bindable(), label }: { value: string; label: string } = $props()

  let open = $state(false)
  const zh = new Intl.DisplayNames(['zh-Hans'], { type: 'region' })
  const options = COUNTRIES.map((c) => ({ ...c, zh: zh.of(c.code) ?? c.code }))

  // Names that start with what's typed first, then a word that does, then anywhere in the name; never letters
  // scattered across it, which is how the default fuzzy match put Afghanistan first for "sin".
  function rank(code: string, search: string, keywords: string[] = []) {
    const q = search.trim().toLowerCase()
    if (!q) return 1
    if (code.toLowerCase() === q) return 1
    const names = keywords.map((k) => k.toLowerCase())
    if (names.some((n) => n.startsWith(q))) return 0.9
    if (names.some((n) => n.split(/[\s&,.-]+/).some((word) => word.startsWith(q)))) return 0.6
    if (names.some((n) => n.includes(q))) return 0.3
    return 0
  }

  function pick(code: string) {
    value = code
    open = false
  }
</script>

<Popover.Root bind:open>
  <Popover.Trigger class="cp-trigger" aria-label={label}>
    {#if value}
      {countryName(value, 'en')} {flag(value)}
    {:else}
      <span class="cp-unset">where?</span>
    {/if}
  </Popover.Trigger>
  <Popover.Portal>
    <Popover.Content class="cp-panel" sideOffset={8} align="start" collisionPadding={12}>
      <Command.Root loop filter={rank}>
        <Command.Input class="cp-search" placeholder="Search countries" />
        <Command.List class="cp-list">
          <Command.Viewport>
            <Command.Empty class="cp-empty">No match</Command.Empty>
            {#each options as country (country.code)}
              <Command.Item
                class="cp-item"
                value={country.code}
                keywords={[country.en, country.zh]}
                onSelect={() => pick(country.code)}
              >
                <span class="cp-flag" aria-hidden="true">{flag(country.code)}</span>
                <span>{country.en}</span>
              </Command.Item>
            {/each}
          </Command.Viewport>
        </Command.List>
      </Command.Root>
    </Popover.Content>
  </Popover.Portal>
</Popover.Root>

<style>
  :global(.cp-trigger) {
    padding: 4px 6px;
    margin: 0 -6px;
    border-radius: 8px;
    color: #fcf9ef;
    transition: background-color 150ms ease;
  }
  :global(.cp-trigger:hover),
  :global(.cp-trigger[data-state='open']) {
    background: rgb(255 255 255 / 0.06);
  }
  .cp-unset {
    font-style: italic;
    color: color-mix(in oklab, #a9b3df 70%, transparent);
  }
  :global(.cp-panel) {
    z-index: 50;
    width: min(300px, calc(100vw - 24px));
    overflow: hidden;
    border-radius: 14px;
    background: #11163f;
    box-shadow:
      inset 0 0 0 1px rgb(255 255 255 / 0.08),
      0 18px 40px -12px rgb(0 0 0 / 0.7);
    color: #d6dcfb;
    font-family: 'Outfit Variable', system-ui, 'PingFang SC', sans-serif;
    transform-origin: var(--bits-popover-content-transform-origin);
  }
  :global(.cp-panel[data-state='open']) {
    animation: cp-in 160ms cubic-bezier(0.23, 1, 0.32, 1);
  }
  @keyframes cp-in {
    from {
      opacity: 0;
      scale: 0.97;
    }
  }
  :global(.cp-search) {
    width: 100%;
    padding: 12px 14px;
    border: 0;
    border-bottom: 1px solid rgb(255 255 255 / 0.08);
    background: transparent;
    color: #fcf9ef;
    font-size: 15px;
    outline: none;
    box-shadow: none;
  }
  :global(.cp-search::placeholder) {
    color: rgb(169 179 223 / 0.6);
  }
  :global(.cp-list) {
    max-height: 260px;
    overflow-y: auto;
    overscroll-behavior: contain;
    padding: 4px;
  }
  :global(.cp-item) {
    display: flex;
    align-items: center;
    gap: 10px;
    padding: 8px 10px;
    border-radius: 8px;
    font-size: 14.5px;
    cursor: pointer;
  }
  :global(.cp-item[data-selected]) {
    background: rgb(255 255 255 / 0.08);
    color: #fcf9ef;
  }
  .cp-flag {
    font-size: 17px;
    line-height: 1;
  }
  :global(.cp-empty) {
    padding: 14px;
    font-size: 14px;
    color: rgb(169 179 223 / 0.7);
  }
  @media (prefers-reduced-motion: reduce) {
    :global(.cp-panel[data-state='open']) {
      animation: none;
    }
  }
</style>

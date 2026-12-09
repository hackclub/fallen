<script lang="ts" module>
  export { default as layout } from '@/layouts/BareLayout.svelte'
</script>

<script lang="ts">
  import { router } from '@inertiajs/svelte'
  import Link from '@/components/Link.svelte'
  import { faireEntries, home } from '@/routes'
  import type { FaireEntryCard } from '@/types'

  // The projects someone is showing at Maker Faire Shenzhen (FaireEntriesController#index): one card each, and a new
  // one to start another. Each opens in the editor (FaireEntries/Show).
  let {
    maker,
    entries,
    can_add,
    site_url,
  }: { maker: boolean; entries: FaireEntryCard[]; can_add: boolean; site_url: string } = $props()

  let adding = $state(false)
  const host = $derived(site_url.replace('https://', ''))

  function add() {
    adding = true
    router.post(faireEntries.create().url, {}, { onFinish: () => (adding = false) })
  }
</script>

<svelte:head><title>Your projects on {host} · Fallen</title></svelte:head>

<div class="faire">
  <header class="bar">
    <Link href={home.index()} class="back">← Fallen</Link>
    <a href={site_url} class="site">{host} ↗</a>
  </header>

  <main>
    <h1>Your projects</h1>

    {#if !maker}
      <p class="closed">Opens once you've qualified for the trip.</p>
    {:else}
      <ul class="cards">
        {#each entries as entry (entry.id)}
          <li>
            <Link href={faireEntries.show(entry.id)} class="card">
              <span class="cover">
                {#if entry.cover}<img src={entry.cover} alt="" />{/if}
              </span>
              <span class="name">{entry.title_en || entry.title_zh || 'Untitled'}</span>
              <span class="state" class:live={entry.published}
                >{entry.published ? 'Live' : 'Not finished'}</span
              >
            </Link>
          </li>
        {/each}
        {#if can_add}
          <li>
            <button type="button" class="card add" disabled={adding} onclick={add}>
              <span class="plus" aria-hidden="true">+</span>
              <span class="name">{adding ? 'Starting…' : 'Add a project'}</span>
            </button>
          </li>
        {/if}
      </ul>
    {/if}
  </main>
</div>

<style>
  .faire {
    --night: #070b2a;
    --ink: #0c1238;
    --cream: #fcf9ef;
    --parchment: #f7dda6;
    --mist: #a9b3df;
    --gold: #dab771;
    min-height: 100vh;
    background: var(--night);
    color: #d6dcfb;
    font-family: 'Outfit Variable', system-ui, sans-serif;
  }
  .bar {
    display: flex;
    justify-content: space-between;
    max-width: 1000px;
    margin: 0 auto;
    padding: 18px 20px;
    font-size: 15px;
  }
  .bar :global(.back),
  .site {
    color: var(--mist);
  }
  main {
    max-width: 1000px;
    margin: 0 auto;
    padding: 24px 20px 80px;
  }
  h1 {
    margin: 0 0 28px;
    font:
      700 clamp(30px, 5vw, 42px) / 1.2 'Lora Variable',
      serif;
    color: var(--cream);
  }
  .closed {
    color: var(--mist);
  }
  .cards {
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(200px, 1fr));
    gap: 18px;
    margin: 0;
    padding: 0;
    list-style: none;
  }
  .cards :global(.card) {
    display: grid;
    gap: 8px;
    width: 100%;
    padding: 6px 6px 14px;
    border-radius: 18px;
    background: var(--ink);
    box-shadow: inset 0 0 0 1px color-mix(in oklab, var(--gold) 30%, transparent);
    text-align: left;
    transition: box-shadow 150ms ease;
  }
  @media (hover: hover) and (pointer: fine) {
    .cards :global(.card:hover) {
      box-shadow: inset 0 0 0 1px color-mix(in oklab, var(--gold) 75%, transparent);
    }
  }
  .cover {
    display: block;
    aspect-ratio: 4 / 5;
    overflow: hidden;
    border-radius: 13px;
    background: #11163f;
  }
  .cover img {
    width: 100%;
    height: 100%;
    object-fit: cover;
  }
  .name {
    padding: 0 8px;
    font:
      700 17px/1.3 'Lora Variable',
      serif;
    color: var(--cream);
  }
  .state {
    padding: 0 8px;
    font-size: 13px;
    color: var(--mist);
  }
  .state.live {
    color: #9fe3b0;
  }
  .add {
    align-content: center;
    justify-items: center;
    min-height: 100%;
    aspect-ratio: 4 / 5.6;
    background: none !important;
    box-shadow: none !important;
    border: 1px dashed color-mix(in oklab, var(--gold) 35%, transparent);
  }
  .plus {
    font-size: 34px;
    line-height: 1;
    color: var(--parchment);
  }
  .add .name {
    font-size: 16px;
    color: var(--parchment);
  }
</style>

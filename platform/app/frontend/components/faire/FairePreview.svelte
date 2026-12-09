<script lang="ts">
  import { CATEGORY_NAMES, countryName, flag } from '@/lib/faire'

  type Fields = {
    category: string
    title_en: string
    title_zh: string
    tagline_en: string
    tagline_zh: string
    story_en: string
    story_zh: string
    makers: { name: string; country: string }[]
    built_with: string[]
    booth: string | null
  }

  // How the entry looks on mfsz.hackclub.com: its card in the gallery, then the top of its own page. Drawn here with
  // the public site's colours and type, from what's typed, so it changes as they write.
  let { entry, photo, lang }: { entry: Fields; photo: string | null; lang: 'en' | 'zh' } = $props()

  const other = $derived(lang === 'en' ? 'zh' : 'en')
  const title = $derived(entry[`title_${lang}`] || entry[`title_${other}`])
  const subtitle = $derived(entry[`title_${lang}`] ? entry[`title_${other}`] : '')
  const tagline = $derived(entry[`tagline_${lang}`])
  const story = $derived(entry[`story_${lang}`].split(/\n\s*\n/).filter((p) => p.trim()))
  const makers = $derived(entry.makers.filter((m) => m.name.trim()))
  const byline = $derived(
    lang === 'en'
      ? makers
          .map((m) => `${m.name} from ${countryName(m.country, 'en') || '…'} ${flag(m.country)}`)
          .join(' and ')
      : makers
          .map((m) => `${flag(m.country)} ${m.name} 来自${countryName(m.country, 'zh') || '…'}`)
          .join('，'),
  )
  const empty = $derived(lang === 'en' ? 'Not written yet' : '还没有填写')
</script>

<div class="preview" lang={lang === 'zh' ? 'zh-Hans' : 'en'}>
  <div class="card">
    <div class="photo">
      {#if photo}<img src={photo} alt="" />{:else}<span class="nophoto"
          >{lang === 'en' ? 'Add a photo' : '添加照片'}</span
        >{/if}
      {#if entry.booth}
        <span class="ribbon"><small>{lang === 'en' ? 'Booth' : '展位'}</small><b>{entry.booth}</b></span>
      {/if}
    </div>
    <div class="meta">
      <p class="name">{title || empty}</p>
      {#if subtitle}<p class="sub">{subtitle}</p>{/if}
      <p class="by">{byline}</p>
    </div>
  </div>

  <div class="page">
    <p class="cat">{CATEGORY_NAMES[entry.category]?.[lang]}</p>
    <p class="tagline" class:missing={!tagline}>{tagline || empty}</p>
    <p class="h">{lang === 'en' ? 'How it was made' : '它是怎么做出来的'}</p>
    {#each story as paragraph, i (i)}
      <p class="story">{paragraph}</p>
    {:else}
      <p class="story missing">{empty}</p>
    {/each}
    {#if entry.built_with.length}
      <p class="h">{lang === 'en' ? 'Built with' : '用到的东西'}</p>
      <p class="story">{entry.built_with.join(' · ')}</p>
    {/if}
  </div>
</div>

<style>
  .preview {
    --night: #070b2a;
    --ink: #0c1238;
    --cream: #fcf9ef;
    --parchment: #f7dda6;
    --periwinkle: #90a8f6;
    --pale: #d6dcfb;
    --mist: #a9b3df;
    --gold: #dab771;
    --saffron: #f9af3f;
    display: grid;
    gap: 20px;
    padding: 20px;
    border-radius: 20px;
    background: var(--night);
    color: var(--pale);
    font-family: 'Lora', 'Songti SC', 'Noto Serif SC', serif;
  }
  .card {
    width: min(100%, 260px);
    margin: 0 auto;
    padding: 6px;
    border-radius: 18px;
    background: linear-gradient(180deg, #141c55, var(--ink));
    box-shadow: inset 0 0 0 1px color-mix(in oklab, var(--gold) 38%, transparent);
  }
  .photo {
    position: relative;
    display: grid;
    place-items: center;
    aspect-ratio: 4 / 5;
    overflow: hidden;
    border-radius: 13px;
    background: #11163f;
  }
  .photo img {
    width: 100%;
    height: 100%;
    object-fit: cover;
  }
  .nophoto {
    font-size: 13px;
    color: var(--mist);
  }
  .ribbon {
    position: absolute;
    top: 0;
    right: 12px;
    display: grid;
    justify-items: center;
    width: 40px;
    padding: 5px 0 12px;
    background: linear-gradient(180deg, var(--parchment), var(--saffron));
    clip-path: polygon(0 0, 100% 0, 100% 100%, 50% 82%, 0 100%);
    color: #11163f;
  }
  .ribbon small {
    font: 700 8px/1 sans-serif;
    letter-spacing: 0.1em;
    text-transform: uppercase;
  }
  .ribbon b {
    font:
      700 18px/1.1 'Lora',
      serif;
  }
  .meta {
    padding: 12px 8px 8px;
  }
  .name {
    margin: 0;
    font-size: 17px;
    font-weight: 700;
    color: var(--cream);
  }
  .sub {
    margin: 2px 0 0;
    font-size: 13px;
    font-style: italic;
    color: var(--periwinkle);
  }
  .by {
    margin: 6px 0 0;
    font:
      600 12px/1.4 system-ui,
      sans-serif;
    color: var(--mist);
  }
  .page {
    border-top: 1px solid color-mix(in oklab, var(--gold) 18%, transparent);
    padding-top: 16px;
  }
  .cat {
    margin: 0;
    font:
      600 12px/1 system-ui,
      sans-serif;
    color: var(--gold);
  }
  .tagline {
    margin: 10px 0 0;
    font-size: 17px;
    line-height: 1.5;
    color: var(--cream);
  }
  .h {
    margin: 18px 0 0;
    font-size: 15px;
    font-weight: 700;
    color: var(--parchment);
  }
  .story {
    margin: 8px 0 0;
    font:
      400 14px/1.75 system-ui,
      sans-serif;
    white-space: pre-line;
  }
  .missing {
    color: color-mix(in oklab, var(--mist) 60%, transparent);
    font-style: italic;
  }
</style>

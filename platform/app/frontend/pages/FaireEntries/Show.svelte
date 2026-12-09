<script lang="ts" module>
  export { default as layout } from '@/layouts/BareLayout.svelte'
</script>

<script lang="ts">
  import { useForm } from '@inertiajs/svelte'
  import { onDestroy, tick } from 'svelte'
  import Link from '@/components/Link.svelte'
  import CountryPicker from '@/components/faire/CountryPicker.svelte'
  import { faire, faireEntries, home } from '@/routes'
  import { csrfToken } from '@/lib/csrf'
  import { CATEGORY_NAMES } from '@/lib/faire'
  import { IMAGE_TYPES, VIDEO_TYPES, uploadImage, uploadVideo } from '@/lib/uploads'
  import type { FaireEntry } from '@/types'

  // A maker's page on mfsz.hackclub.com (FaireEntriesController), edited in place: it's laid out and lettered like
  // the public page, and they type where the words will show. One language at a time; Translate fills the other in a
  // job, then this switches to it so they can read it over.
  let {
    maker,
    entry,
    categories,
    direct_upload_url,
    site_url,
  }: {
    maker: boolean
    entry: FaireEntry | null
    categories: string[]
    direct_upload_url: string
    site_url: string
  } = $props()

  type Lang = 'en' | 'zh'
  const NAMES: Record<Lang, string> = { en: 'English', zh: '中文' }
  const MAX_PHOTOS = 6
  const MAX_MAKERS = 6
  const TEXT = ['title', 'tagline', 'story'] as const

  // svelte-ignore state_referenced_locally
  const start = entry
  const form = useForm({
    category: start?.category ?? 'other',
    title_en: start?.title_en ?? '',
    title_zh: start?.title_zh ?? '',
    tagline_en: start?.tagline_en ?? '',
    tagline_zh: start?.tagline_zh ?? '',
    story_en: start?.story_en ?? '',
    story_zh: start?.story_zh ?? '',
    link: start?.link ?? '',
    makers: start?.makers.length ? start.makers : [{ name: '', country: '' }],
    parts: start?.built_with.join(', ') ?? '',
    photos: start?.photos ?? [],
    video: start?.video ?? null,
  })

  let lang = $state<Lang>('en')
  const other = $derived<Lang>(lang === 'en' ? 'zh' : 'en')
  let translating = $state(false)
  let translated = $state<Lang | null>(null)
  let problem = $state<string | null>(null)
  let uploading = $state(false)
  let videoProgress = $state<number | null>(null)
  let videoPicker = $state<HTMLInputElement>()
  let picker = $state<HTMLInputElement>()

  const builtWith = $derived(
    form.parts
      .split(/[,，、\n]/)
      .map((p) => p.trim())
      .filter(Boolean),
  )
  const written = (l: Lang) => TEXT.every((key) => form[`${key}_${l}`].trim())
  const missing = $derived([
    ...(['en', 'zh'] as const).flatMap((l) =>
      TEXT.filter((key) => !form[`${key}_${l}`].trim()).map(
        (key) => `${NAMES[l]} ${key === 'title' ? 'name' : key === 'tagline' ? 'sentence' : 'story'}`,
      ),
    ),
    ...(form.photos.length ? [] : ['a photo']),
    ...(form.link.trim() ? [] : ['a source link']),
    ...(form.makers.every((m) => m.name.trim() && m.country) ? [] : ['who made it']),
  ])

  function payload() {
    return {
      entry: {
        category: form.category,
        title_en: form.title_en,
        title_zh: form.title_zh,
        tagline_en: form.tagline_en,
        tagline_zh: form.tagline_zh,
        story_en: form.story_en,
        story_zh: form.story_zh,
        link: form.link,
        makers: form.makers,
        built_with: builtWith,
        photos: form.photos.map((p) => p.id),
        video: form.video?.id ?? '',
      },
    }
  }

  function save() {
    form.transform(payload).patch(faire().url, { preserveScroll: true, onSuccess: () => form.defaults() })
  }

  // The text grows with what's typed, like it will on the public page.
  function fit() {
    for (const area of document.querySelectorAll<HTMLTextAreaElement>('textarea[data-fit]')) {
      area.style.height = 'auto'
      area.style.height = `${area.scrollHeight}px`
    }
  }
  $effect(() => {
    void [lang, form.title_en, form.title_zh, form.tagline_en, form.tagline_zh, form.story_en, form.story_zh]
    void tick().then(fit)
  })

  let poll: ReturnType<typeof setTimeout> | undefined
  onDestroy(() => clearTimeout(poll))

  async function translate() {
    const from = lang
    const to = other
    translating = true
    problem = null
    const response = await fetch(faireEntries.translate().url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Accept: 'application/json',
        'X-CSRF-Token': csrfToken(),
      },
      body: JSON.stringify({ from, ...payload() }),
    }).catch(() => null)
    if (!response?.ok) {
      translating = false
      problem = "Couldn't start the translation. Try again in a moment."
      return
    }
    const check = async () => {
      const answer = await fetch(faireEntries.translation().url, { headers: { Accept: 'application/json' } })
        .then((r) => (r.ok ? r.json() : null))
        .catch(() => null)
      if (answer?.state === 'pending' || !answer) return void (poll = setTimeout(check, 1500))
      translating = false
      if (answer.state === 'failed')
        return void (problem = "The translation didn't work. Try again in a moment.")
      for (const key of TEXT) form[`${key}_${to}`] = answer[`${key}_${to}`]
      form.defaults()
      translated = to
      lang = to
      window.scrollTo({ top: 0, behavior: 'smooth' })
    }
    poll = setTimeout(check, 1500)
  }

  // A short clip of it working, played on the public page from the site itself (YouTube is blocked in China).
  async function addVideo(file: File | undefined) {
    if (!file) return
    videoProgress = 0
    problem = null
    try {
      const video = await uploadVideo(file, direct_upload_url, (f) => (videoProgress = f))
      form.video = { id: video.id, url: video.url }
    } catch (e) {
      problem = e instanceof Error ? e.message : "That video didn't upload"
    } finally {
      videoProgress = null
    }
  }

  async function addPhotos(files: File[]) {
    const picked = files.filter((f) => IMAGE_TYPES.includes(f.type)).slice(0, MAX_PHOTOS - form.photos.length)
    if (!picked.length) return
    uploading = true
    problem = null
    try {
      for (const file of picked) {
        const image = await uploadImage(file, direct_upload_url)
        form.photos = [...form.photos, { id: image.id, url: image.url }]
      }
    } catch (e) {
      problem = e instanceof Error ? e.message : "That photo didn't upload"
    } finally {
      uploading = false
    }
  }

  const errors = $derived(Object.values(form.errors).filter(Boolean))
  const host = $derived(site_url.replace('https://', ''))
</script>

<svelte:head><title>Your page on {host} · Fallen</title></svelte:head>

<div class="faire" lang={lang === 'zh' ? 'zh-Hans' : 'en'}>
  <header class="bar">
    <Link href={home.index()} class="back">← Fallen</Link>
    {#if maker && entry}
      <div class="langs" role="group" aria-label="Language you're writing in">
        {#each ['en', 'zh'] as const as l (l)}
          <button type="button" aria-pressed={lang === l} onclick={() => (lang = l)}>
            {NAMES[l]}{#if !written(l)}<span class="dot" aria-label="not finished"></span>{/if}
          </button>
        {/each}
      </div>
    {/if}
  </header>

  {#if !maker || !entry}
    <main class="closed">
      <p class="closed-title">Your page on {host}</p>
      <p>
        Everyone who qualified for the trip writes the page visitors see when they scan the banner at Maker
        Faire Shenzhen. Yours opens once you've qualified.
      </p>
      <a href={site_url}>See the gallery →</a>
    </main>
  {:else}
    <main class="page">
      <section class="media">
        <div class="cover" class:empty={!form.photos.length}>
          {#if form.photos[0]}
            <img src={form.photos[0].url} alt="" />
          {:else}
            <button type="button" class="add-cover" disabled={uploading} onclick={() => picker?.click()}>
              {uploading ? 'Uploading…' : 'Add a photo of it'}
            </button>
          {/if}
        </div>
        {#if form.photos.length}
          <ul class="thumbs">
            {#each form.photos as photo, i (photo.id)}
              <li>
                <img src={photo.url} alt="" />
                <button
                  type="button"
                  aria-label="Remove photo {i + 1}"
                  onclick={() => (form.photos = form.photos.filter((p) => p.id !== photo.id))}>×</button
                >
              </li>
            {/each}
            {#if form.photos.length < MAX_PHOTOS}
              <li>
                <button type="button" class="add" disabled={uploading} onclick={() => picker?.click()}>
                  {uploading ? '…' : '+'}
                </button>
              </li>
            {/if}
          </ul>
        {/if}
        <input
          bind:this={picker}
          type="file"
          accept={IMAGE_TYPES.join(',')}
          multiple
          hidden
          onchange={(e) => void addPhotos([...(e.currentTarget.files ?? [])])}
        />

        <div class="demo">
          {#if form.video}
            <!-- svelte-ignore a11y_media_has_caption -->
            <video src={form.video.url} controls playsinline preload="metadata"></video>
            <button type="button" class="demo-remove" onclick={() => (form.video = null)}>Remove video</button
            >
          {:else}
            <button
              type="button"
              class="demo-add"
              disabled={videoProgress !== null}
              onclick={() => videoPicker?.click()}
            >
              {#if videoProgress !== null}
                Uploading video… {Math.round(videoProgress * 100)}%
              {:else}
                <span>Add a demo video</span>
                <small>MP4, up to 50 MB. A short clip of it working is plenty.</small>
              {/if}
            </button>
          {/if}
          <input
            bind:this={videoPicker}
            type="file"
            accept={VIDEO_TYPES.join(',')}
            hidden
            onchange={(e) => void addVideo(e.currentTarget.files?.[0])}
          />
        </div>
      </section>

      <article class="sheet">
        {#if translated === lang}
          <p class="note">
            Translated from {NAMES[other]} by AI. Read it over and fix anything that sounds off before you save.
          </p>
        {/if}

        <label class="visually-hidden" for="title">Name ({NAMES[lang]})</label>
        <textarea
          id="title"
          class="name"
          data-fit
          rows="1"
          maxlength="80"
          placeholder={lang === 'en' ? 'What is it called?' : '它叫什么名字？'}
          bind:value={form[`title_${lang}`]}></textarea>
        {#if form[`title_${other}`]}<p class="other-name">{form[`title_${other}`]}</p>{/if}

        <label class="visually-hidden" for="tagline">One sentence ({NAMES[lang]})</label>
        <textarea
          id="tagline"
          class="tagline"
          data-fit
          rows="1"
          maxlength="200"
          placeholder={lang === 'en' ? 'One sentence: what does it do?' : '用一句话说说它能做什么'}
          bind:value={form[`tagline_${lang}`]}></textarea>

        <div class="byline">
          <span>{lang === 'en' ? 'By' : '作者'}</span>
          {#each form.makers as person, i (i)}
            {#if i > 0}<span>{lang === 'en' ? 'and' : '、'}</span>{/if}
            <span class="person">
              <input
                class="who"
                size="1"
                maxlength="40"
                placeholder={lang === 'en' ? 'first name' : '名字'}
                aria-label="Maker {i + 1}'s first name"
                bind:value={person.name}
                style="width: calc({person.name.length || 10}ch + 14px)"
              />
              <span>{lang === 'en' ? 'from' : '来自'}</span>
              <CountryPicker bind:value={person.country} {lang} label="{person.name || 'Maker'}'s country" />
              {#if form.makers.length > 1}
                <button
                  type="button"
                  class="x"
                  aria-label="Remove {person.name || 'this person'}"
                  onclick={() => (form.makers = form.makers.filter((_, j) => j !== i))}>×</button
                >
              {/if}
            </span>
          {/each}
          {#if form.makers.length < MAX_MAKERS}
            <button
              type="button"
              class="more"
              onclick={() => (form.makers = [...form.makers, { name: '', country: '' }])}
              >{lang === 'en' ? '+ someone else' : '+ 还有别人'}</button
            >
          {/if}
        </div>

        <h2>{lang === 'en' ? 'How it was made' : '它是怎么做出来的'}</h2>
        <label class="visually-hidden" for="story">Story ({NAMES[lang]})</label>
        <textarea
          id="story"
          class="story"
          data-fit
          rows="4"
          maxlength="3000"
          placeholder={lang === 'en'
            ? 'Why you built it, how it works, what went wrong on the way. A blank line starts a new paragraph.'
            : '为什么做它、它怎么工作、过程中遇到了什么问题。空一行开始新的一段。'}
          bind:value={form[`story_${lang}`]}></textarea>

        <h2>{lang === 'en' ? 'Built with' : '用到的东西'}</h2>
        <input
          class="parts"
          placeholder="RP2040, KiCad, 3D printing"
          aria-label="Built with"
          bind:value={form.parts}
        />

        <div class="facts">
          <label>
            <span>Kind</span>
            <select bind:value={form.category}>
              {#each categories as key (key)}<option value={key}>{CATEGORY_NAMES[key]?.[lang]}</option>{/each}
            </select>
          </label>
          <label>
            <span>Source</span>
            <input type="url" placeholder="https://github.com/…" bind:value={form.link} />
          </label>
          {#if entry.booth}<p><span>Booth</span> {entry.booth}</p>{/if}
        </div>
      </article>
    </main>

    <footer class="dock">
      <p class="status" aria-live="polite">
        {#if translating}
          Translating to {NAMES[other]}…
        {:else if problem}
          <span class="bad">{problem}</span>
        {:else if errors.length}
          <span class="bad">{errors[0]}</span>
        {:else if form.isDirty}
          Not saved yet
        {:else if entry.published}
          Live on <a href={site_url}>{host}</a>
        {:else if missing.length}
          Goes live once it has {missing.slice(0, 3).join(', ')}{missing.length > 3
            ? ` and ${missing.length - 3} more`
            : ''}
        {:else}
          Saved
        {/if}
      </p>
      <button type="button" class="ghost" disabled={translating || !written(lang)} onclick={translate}>
        Translate to {NAMES[other]}
      </button>
      <button
        type="button"
        class="pill"
        disabled={form.processing || uploading || translating || !form.isDirty}
        onclick={save}
      >
        {form.processing ? 'Saving…' : 'Save'}
      </button>
    </footer>
  {/if}
</div>

<style>
  .faire {
    --night: #070b2a;
    --ink: #0c1238;
    --cream: #fcf9ef;
    --parchment: #f7dda6;
    --periwinkle: #90a8f6;
    --pale: #d6dcfb;
    --mist: #a9b3df;
    --gold: #dab771;
    --saffron: #f9af3f;
    --hairline: color-mix(in oklab, var(--gold) 30%, transparent);
    --serif: 'Lora Variable', 'Songti SC', 'Noto Serif SC', 'STSong', serif;
    --sans: 'Outfit Variable', system-ui, 'PingFang SC', sans-serif;
    min-height: 100vh;
    padding-bottom: 120px;
    background: var(--night);
    color: var(--pale);
    font-family: var(--sans);
  }
  :global(.faire .visually-hidden) {
    position: absolute;
    width: 1px;
    height: 1px;
    overflow: hidden;
    clip-path: inset(50%);
    white-space: nowrap;
  }

  .bar {
    display: flex;
    align-items: center;
    justify-content: space-between;
    max-width: 1200px;
    margin: 0 auto;
    padding: 18px 20px;
  }
  .bar :global(.back) {
    font-size: 15px;
    color: var(--mist);
  }
  .langs {
    display: flex;
    gap: 4px;
    padding: 3px;
    border-radius: 999px;
    background: rgb(255 255 255 / 0.06);
  }
  .langs button {
    display: inline-flex;
    align-items: center;
    gap: 6px;
    padding: 7px 14px;
    border-radius: 999px;
    font-size: 14px;
    font-weight: 600;
    color: var(--mist);
  }
  .langs button[aria-pressed='true'] {
    background: var(--cream);
    color: #40455b;
  }
  .dot {
    width: 6px;
    height: 6px;
    border-radius: 50%;
    background: var(--saffron);
  }

  .closed {
    max-width: 32em;
    margin: 18vh auto 0;
    padding: 0 20px;
    text-align: center;
    line-height: 1.7;
  }
  .closed-title {
    font: 700 28px/1.2 var(--serif);
    color: var(--parchment);
  }
  .closed a {
    color: var(--parchment);
    text-decoration: underline;
  }

  .page {
    display: grid;
    gap: 28px;
    max-width: 1200px;
    margin: 0 auto;
    padding: 0 20px;
  }
  @media (min-width: 900px) {
    .page {
      grid-template-columns: minmax(0, 1.1fr) minmax(0, 1fr);
      gap: 56px;
      align-items: start;
    }
    .media {
      position: sticky;
      top: 20px;
    }
  }

  .cover {
    aspect-ratio: 4 / 3.6;
    overflow: hidden;
    border-radius: 20px;
    background: var(--ink);
  }
  .cover.empty {
    border: 1px dashed var(--hairline);
  }
  .cover img {
    width: 100%;
    height: 100%;
    object-fit: cover;
  }
  .add-cover {
    width: 100%;
    height: 100%;
    font: italic 500 17px/1 var(--serif);
    color: var(--mist);
  }
  .add-cover:hover {
    color: var(--parchment);
  }
  .thumbs {
    display: flex;
    flex-wrap: wrap;
    gap: 8px;
    margin: 10px 0 0;
    padding: 0;
    list-style: none;
  }
  .thumbs li {
    position: relative;
    width: 64px;
    height: 64px;
    overflow: hidden;
    border-radius: 10px;
    background: var(--ink);
  }
  .thumbs img {
    width: 100%;
    height: 100%;
    object-fit: cover;
  }
  .thumbs li button {
    position: absolute;
    top: 3px;
    right: 3px;
    width: 20px;
    height: 20px;
    border-radius: 50%;
    background: rgb(7 11 42 / 0.75);
    color: var(--cream);
    font-size: 13px;
    line-height: 1;
  }
  .demo {
    margin-top: 16px;
  }
  .demo video {
    width: 100%;
    border-radius: 14px;
    background: #000;
  }
  .demo-add {
    display: grid;
    gap: 4px;
    width: 100%;
    padding: 16px;
    border: 1px dashed var(--hairline);
    border-radius: 14px;
    text-align: left;
    color: var(--parchment);
  }
  .demo-add span {
    font: italic 500 16px/1.3 var(--serif);
  }
  .demo-add small {
    font-size: 13px;
    color: var(--mist);
  }
  .demo-add:hover {
    background: rgb(255 255 255 / 0.03);
  }
  .demo-remove {
    margin-top: 6px;
    font-size: 13px;
    color: var(--mist);
  }
  .demo-remove:hover {
    color: var(--parchment);
  }
  .thumbs li button.add {
    position: static;
    width: 100%;
    height: 100%;
    border-radius: 10px;
    border: 1px dashed var(--hairline);
    background: none;
    font-size: 22px;
    color: var(--mist);
  }

  /* The words, set the way the public page sets them; a field looks like text until it has focus. */
  .sheet textarea,
  .sheet input,
  .sheet select {
    width: 100%;
    padding: 4px 8px;
    margin: 0 -8px;
    border: 0;
    border-radius: 8px;
    background: transparent;
    color: inherit;
    font: inherit;
    resize: none;
    outline: none;
    box-shadow: none;
    transition: background-color 150ms ease;
  }
  .sheet :is(textarea, input, select):hover {
    background: rgb(255 255 255 / 0.03);
  }
  .sheet :is(textarea, input, select):focus {
    background: rgb(255 255 255 / 0.06);
  }
  .sheet ::placeholder {
    color: color-mix(in oklab, var(--mist) 55%, transparent);
    font-style: italic;
  }
  .note {
    margin: 0 0 18px;
    padding: 10px 14px;
    border-radius: 12px;
    background: color-mix(in oklab, var(--saffron) 12%, transparent);
    font-size: 14px;
    color: var(--parchment);
  }
  .name {
    font: 700 clamp(30px, 5vw, 46px) / 1.15 var(--serif) !important;
    color: var(--cream) !important;
  }
  .other-name {
    margin: 4px 0 0;
    font: italic 500 18px/1.3 var(--serif);
    color: var(--periwinkle);
  }
  .tagline {
    margin-top: 16px !important;
    font: 400 19px/1.5 var(--serif) !important;
    color: var(--cream) !important;
  }
  .byline {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 4px 6px;
    margin-top: 18px;
    font-size: 15px;
    color: var(--mist);
  }
  .person {
    display: inline-flex;
    align-items: center;
    gap: 6px;
  }
  .byline .who {
    margin: 0;
    padding: 4px 6px;
    font-weight: 600;
    color: var(--cream);
  }
  .facts option {
    background: var(--ink);
  }
  .x,
  .more {
    font-size: 14px;
    color: var(--mist);
  }
  .more:hover,
  .x:hover {
    color: var(--parchment);
  }
  .sheet h2 {
    margin: 40px 0 10px;
    font: 700 19px/1.3 var(--serif);
    color: var(--parchment);
  }
  .story {
    font-size: 16.5px !important;
    line-height: 1.85 !important;
  }
  .parts {
    font-size: 15px !important;
  }
  .facts {
    display: grid;
    gap: 8px;
    margin-top: 40px;
    padding-top: 18px;
    border-top: 1px solid var(--hairline);
    font-size: 14px;
  }
  .facts label,
  .facts p {
    display: grid;
    grid-template-columns: 70px 1fr;
    align-items: center;
    margin: 0;
  }
  .facts span {
    color: var(--mist);
  }
  .facts select,
  .facts input {
    margin: 0;
  }

  .dock {
    position: fixed;
    inset: auto 0 0;
    z-index: 10;
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 10px 14px;
    padding: 14px max(20px, calc((100vw - 1160px) / 2)) calc(14px + env(safe-area-inset-bottom));
    background: color-mix(in oklab, var(--night) 88%, transparent);
    backdrop-filter: blur(12px);
    border-top: 1px solid rgb(255 255 255 / 0.06);
  }
  .status {
    flex: 1 1 240px;
    margin: 0;
    font-size: 14px;
    color: var(--mist);
  }
  .status a {
    color: var(--parchment);
    text-decoration: underline;
  }
  .bad {
    color: #ff9a8f;
  }
  .ghost {
    padding: 10px 16px;
    border-radius: 999px;
    border: 1px solid var(--hairline);
    font-size: 15px;
    font-weight: 600;
    color: var(--parchment);
  }
  .pill {
    padding: 10px 26px;
    border-radius: 999px;
    background: var(--cream);
    font-size: 15px;
    font-weight: 800;
    color: #40455b;
  }
  .ghost:disabled,
  .pill:disabled {
    opacity: 0.45;
    cursor: default;
  }
  .ghost,
  .pill {
    transition: scale 160ms cubic-bezier(0.23, 1, 0.32, 1);
  }
  .ghost:not(:disabled):active,
  .pill:not(:disabled):active {
    scale: 0.97;
  }
</style>

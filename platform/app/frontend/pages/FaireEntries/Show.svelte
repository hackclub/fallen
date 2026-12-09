<script lang="ts" module>
  export { default as layout } from '@/layouts/BareLayout.svelte'
</script>

<script lang="ts">
  import { router, useForm } from '@inertiajs/svelte'
  import { onDestroy } from 'svelte'
  import Link from '@/components/Link.svelte'
  import Wordmark from '@/components/Wordmark.svelte'
  import FairePreview from '@/components/faire/FairePreview.svelte'
  import { faire, faireEntries, home } from '@/routes'
  import { CATEGORY_NAMES, COUNTRIES } from '@/lib/faire'
  import { IMAGE_TYPES, uploadImage } from '@/lib/uploads'
  import type { FaireEntry } from '@/types'
  import sky from '@/assets/hero/starry-bg.webp'

  // A qualified maker's entry on mfsz.hackclub.com (FaireEntriesController), in English and Chinese. It shows on the
  // public site as soon as everything is filled in. Translate saves first, then fills the other language in a job,
  // and this page checks back until it's done.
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

  const MAX_PHOTOS = 6
  const MAX_MAKERS = 6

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
  })

  let lang = $state<'en' | 'zh'>('en')
  let uploading = $state(false)
  let uploadError = $state<string | null>(null)
  let input = $state<HTMLInputElement>()

  const pending = $derived(entry?.translation_state === 'pending')
  const builtWith = $derived(
    form.parts
      .split(/[,，\n]/)
      .map((p) => p.trim())
      .filter(Boolean),
  )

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
      },
    }
  }

  function save(event: SubmitEvent) {
    event.preventDefault()
    form.transform(payload).patch(faire().url, { preserveScroll: true })
  }

  function translate(from: 'en' | 'zh') {
    router.post(
      faireEntries.translate().url,
      { from, ...payload() },
      { preserveScroll: true, preserveState: true },
    )
  }

  // While the job works, ask for the entry again every two seconds; when it's back, take the translated language.
  let timer: ReturnType<typeof setInterval> | undefined
  $effect(() => {
    if (!pending) return
    timer = setInterval(() => router.reload({ only: ['entry'] }), 2000)
    return () => clearInterval(timer)
  })
  let wasPending = $state(false)
  $effect(() => {
    if (pending) wasPending = true
    else if (wasPending && entry) {
      wasPending = false
      for (const key of ['title', 'tagline', 'story'] as const)
        for (const l of ['en', 'zh'] as const) form[`${key}_${l}`] = entry[`${key}_${l}`]
    }
  })
  onDestroy(() => clearInterval(timer))

  async function addPhotos(files: File[]) {
    const picked = files.filter((f) => IMAGE_TYPES.includes(f.type)).slice(0, MAX_PHOTOS - form.photos.length)
    if (!picked.length) return
    uploading = true
    uploadError = null
    try {
      for (const file of picked) {
        const image = await uploadImage(file, direct_upload_url)
        form.photos = [...form.photos, { id: image.id, url: image.url }]
      }
    } catch (e) {
      uploadError = e instanceof Error ? e.message : 'Upload failed'
    } finally {
      uploading = false
    }
  }

  const inputClass =
    'mt-1 w-full rounded-lg border border-white/15 bg-white/5 px-3 py-2 text-white placeholder:text-sky-ice/35 focus:border-sky-gold focus:ring-0'
</script>

<svelte:head><title>Your Maker Faire page · Fallen</title></svelte:head>

<div class="relative min-h-screen overflow-x-clip bg-sky-deep text-white">
  <img
    src={sky}
    alt=""
    aria-hidden="true"
    class="pointer-events-none fixed inset-0 h-full w-full object-cover"
  />

  <Link href={home.index()} aria-label="Fallen" class="absolute top-4 left-4 z-10 sm:top-6 sm:left-6">
    <Wordmark onDark class="h-12 sm:h-14" />
  </Link>

  <div class="relative mx-auto max-w-6xl px-4 pt-24 pb-16 font-outfit">
    <h1 class="font-lora text-3xl font-bold text-gold">Your Maker Faire page</h1>

    {#if !maker || !entry}
      <section class="sky-card mt-6 max-w-lg">
        <p>
          This is where people who qualified for the trip write the page visitors see when they scan the code
          at Maker Faire Shenzhen. It opens once you've qualified.
        </p>
        <a href={site_url} class="btn-sky mt-5">See the gallery</a>
      </section>
    {:else}
      <p class="mt-2 max-w-2xl text-sky-ice/80">
        Visitors scan the banner at Maker Faire Shenzhen and land on <a href={site_url} class="underline"
          >{site_url.replace('https://', '')}</a
        >. Write it once in either language and press Translate for the other; check the translation reads
        right. It goes live as soon as both languages, a maker and a photo are in.
      </p>

      <div class="mt-8 grid gap-8 lg:grid-cols-[minmax(0,1fr)_360px]">
        <form class="space-y-7" onsubmit={save}>
          <div class="sky-card space-y-5">
            <div class="flex flex-wrap items-center justify-between gap-3">
              <h2 class="font-lora text-lg font-bold text-cream">The words</h2>
              <div class="flex gap-2">
                <button
                  type="button"
                  class="btn-sky text-sm"
                  disabled={pending}
                  onclick={() => translate('en')}
                >
                  English → 中文
                </button>
                <button
                  type="button"
                  class="btn-sky text-sm"
                  disabled={pending}
                  onclick={() => translate('zh')}
                >
                  中文 → English
                </button>
              </div>
            </div>
            {#if pending}<p class="text-sm text-sky-gold">
                Translating… this takes about half a minute.
              </p>{/if}
            {#if entry.translation_state === 'failed'}
              <p class="text-sm text-hc-red">The translation didn't work. Try again in a moment.</p>
            {/if}

            {#each [['title', 'Name', 80], ['tagline', 'One sentence about what it does', 200]] as const as [key, label, max] (key)}
              <div class="grid gap-3 sm:grid-cols-2">
                <label class="block">
                  <span class="sky-label">{label} (English)</span>
                  <input class={inputClass} maxlength={max} bind:value={form[`${key}_en`]} />
                  {#if form.errors[`${key}_en`]}<span class="text-sm text-hc-red"
                      >{form.errors[`${key}_en`]}</span
                    >{/if}
                </label>
                <label class="block">
                  <span class="sky-label">{label} (中文)</span>
                  <input class={inputClass} maxlength={max} lang="zh-Hans" bind:value={form[`${key}_zh`]} />
                </label>
              </div>
            {/each}

            <div class="grid gap-3 sm:grid-cols-2">
              <label class="block">
                <span class="sky-label">How you made it (English). A blank line starts a new paragraph.</span>
                <textarea class="{inputClass} h-56" maxlength="3000" bind:value={form.story_en}></textarea>
              </label>
              <label class="block">
                <span class="sky-label">How you made it (中文)</span>
                <textarea class="{inputClass} h-56" maxlength="3000" lang="zh-Hans" bind:value={form.story_zh}
                ></textarea>
              </label>
            </div>
          </div>

          <div class="sky-card space-y-5">
            <h2 class="font-lora text-lg font-bold text-cream">Photos</h2>
            <p class="text-sm text-sky-ice/70">The first one is the cover. Up to {MAX_PHOTOS}.</p>
            <div class="grid grid-cols-3 gap-3 sm:grid-cols-6">
              {#each form.photos as photo, i (photo.id)}
                <div class="relative aspect-[4/5] overflow-hidden rounded-lg bg-white/5">
                  <img src={photo.url} alt="" class="h-full w-full object-cover" />
                  <button
                    type="button"
                    class="absolute top-1 right-1 rounded-full bg-sky-night/80 px-2 text-sm"
                    aria-label="Remove photo {i + 1}"
                    onclick={() => (form.photos = form.photos.filter((p) => p.id !== photo.id))}>×</button
                  >
                </div>
              {/each}
              {#if form.photos.length < MAX_PHOTOS}
                <button
                  type="button"
                  class="grid aspect-[4/5] place-items-center rounded-lg border border-dashed border-white/25 text-sm text-sky-ice/70 hover:bg-white/5"
                  disabled={uploading}
                  onclick={() => input?.click()}>{uploading ? 'Uploading…' : '+ Add'}</button
                >
              {/if}
            </div>
            <input
              bind:this={input}
              type="file"
              accept={IMAGE_TYPES.join(',')}
              multiple
              hidden
              onchange={(e) => void addPhotos([...(e.currentTarget.files ?? [])])}
            />
            {#if uploadError}<p class="text-sm text-hc-red">{uploadError}</p>{/if}
            {#if form.errors.photos}<p class="text-sm text-hc-red">{form.errors.photos}</p>{/if}
          </div>

          <div class="sky-card space-y-5">
            <h2 class="font-lora text-lg font-bold text-cream">Details</h2>
            <div>
              <span class="sky-label">Who made it. First names only.</span>
              {#each form.makers as person, i (i)}
                <div class="mt-2 flex gap-2">
                  <input
                    class={inputClass}
                    maxlength="40"
                    placeholder="First name"
                    bind:value={person.name}
                  />
                  <select class="{inputClass} bg-sky-night" bind:value={person.country}>
                    <option value="">Country</option>
                    {#each COUNTRIES as country (country.code)}<option value={country.code}
                        >{country.en}</option
                      >{/each}
                  </select>
                  {#if form.makers.length > 1}
                    <button
                      type="button"
                      class="btn-sky mt-1"
                      aria-label="Remove {person.name || 'this person'}"
                      onclick={() => (form.makers = form.makers.filter((_, j) => j !== i))}>×</button
                    >
                  {/if}
                </div>
              {/each}
              {#if form.makers.length < MAX_MAKERS}
                <button
                  type="button"
                  class="mt-2 text-sm text-sky-gold"
                  onclick={() => (form.makers = [...form.makers, { name: '', country: '' }])}
                  >+ Someone else made it with you</button
                >
              {/if}
              {#if form.errors.makers}<p class="text-sm text-hc-red">{form.errors.makers}</p>{/if}
            </div>

            <div class="grid gap-3 sm:grid-cols-2">
              <label class="block">
                <span class="sky-label">Kind of project</span>
                <select class="{inputClass} bg-sky-night" bind:value={form.category}>
                  {#each categories as key (key)}<option value={key}
                      >{CATEGORY_NAMES[key]?.en} · {CATEGORY_NAMES[key]?.zh}</option
                    >{/each}
                </select>
              </label>
              <label class="block">
                <span class="sky-label">Link to the source (optional)</span>
                <input
                  class={inputClass}
                  type="url"
                  placeholder="https://github.com/…"
                  bind:value={form.link}
                />
                {#if form.errors.link}<span class="text-sm text-hc-red">{form.errors.link}</span>{/if}
              </label>
            </div>
            <label class="block">
              <span class="sky-label">What it's built with, separated by commas</span>
              <input class={inputClass} placeholder="RP2040, KiCad, 3D printing" bind:value={form.parts} />
            </label>
          </div>

          <div class="flex items-center gap-4">
            <button type="submit" class="btn-sky-gold" disabled={form.processing || uploading || pending}>
              {form.processing ? 'Saving…' : 'Save'}
            </button>
            {#if entry.published}
              <a href={site_url} class="text-sm text-sky-ice/80 underline"
                >It's live on {site_url.replace('https://', '')}</a
              >
            {/if}
          </div>
        </form>

        <aside class="lg:sticky lg:top-6 lg:self-start">
          <div class="mb-3 flex items-center justify-between">
            <span class="sky-label">Preview</span>
            <div class="flex gap-1 text-sm">
              <button type="button" class:text-sky-gold={lang === 'en'} onclick={() => (lang = 'en')}
                >English</button
              >
              <span class="text-sky-ice/40">/</span>
              <button type="button" class:text-sky-gold={lang === 'zh'} onclick={() => (lang = 'zh')}
                >中文</button
              >
            </div>
          </div>
          <FairePreview
            {lang}
            photo={form.photos[0]?.url ?? null}
            entry={{ ...form, built_with: builtWith, booth: entry.booth }}
          />
        </aside>
      </div>
    {/if}
  </div>
</div>

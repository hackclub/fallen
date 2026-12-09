<script lang="ts">
  import { onDestroy, onMount } from 'svelte'
  import type { FilePond } from 'filepond'
  import { IMAGE_TYPES, VIDEO_TYPES, uploadImage, uploadVideo, type UploadedImage } from '@/lib/uploads'

  type Upload = { id: string; url: string }

  // FilePond on the /faire editor, for the photos (several, dragged into order, the first is the cover) or the demo
  // video (one MP4). Files still go through our own upload (lib/uploads), so R2 and UploadsController's checks are
  // the same as everywhere else; FilePond is the drop zone, the progress and the reordering. Loaded only here.
  let {
    kind,
    files,
    uploadUrl,
    onchange,
  }: {
    kind: 'photos' | 'video'
    files: Upload[]
    uploadUrl: string
    onchange: (files: Upload[], busy: boolean) => void
  } = $props()

  const PROCESSING = 3
  const QUEUED = 9
  let input = $state<HTMLInputElement>()
  let pond: FilePond | undefined

  onMount(async () => {
    const [filepond, preview, poster, type, size] = await Promise.all([
      import('filepond'),
      import('filepond-plugin-image-preview'),
      import('filepond-plugin-file-poster'),
      import('filepond-plugin-file-validate-type'),
      import('filepond-plugin-file-validate-size'),
      import('filepond/dist/filepond.min.css'),
      import('filepond-plugin-image-preview/dist/filepond-plugin-image-preview.min.css'),
      import('filepond-plugin-file-poster/dist/filepond-plugin-file-poster.min.css'),
    ])
    filepond.registerPlugin(preview.default, poster.default, type.default, size.default)

    const photos = kind === 'photos'
    const urls = new Map(files.map((f) => [f.id, f.url]))
    const emit = () => {
      const items = pond?.getFiles() ?? []
      // The first photo is the cover on the public page, so it wears a tag saying so wherever it's dragged.
      if (photos)
        items.forEach((f, i) =>
          document.getElementById(`filepond--item-${f.id}`)?.toggleAttribute('data-cover', i === 0),
        )
      onchange(
        items.filter((f) => f.serverId).map((f) => ({ id: f.serverId, url: urls.get(f.serverId) ?? '' })),
        items.some((f) => f.status === PROCESSING || f.status === QUEUED),
      )
    }

    pond = filepond.create(input!, {
      credits: false,
      allowMultiple: photos,
      maxFiles: photos ? 6 : 1,
      allowReorder: photos,
      itemInsertLocation: 'after',
      acceptedFileTypes: photos ? IMAGE_TYPES : VIDEO_TYPES,
      labelFileTypeNotAllowed: photos
        ? 'Photos need to be PNG, JPEG, GIF or WebP'
        : 'The video needs to be an MP4',
      fileValidateTypeLabelExpectedTypes: '',
      maxFileSize: photos ? '10MB' : '50MB',
      imagePreviewHeight: 170,
      labelFileProcessing: 'Uploading',
      labelFileProcessingComplete: 'Uploaded',
      labelTapToCancel: 'tap to cancel',
      labelTapToUndo: '',
      labelFileProcessingError: "Didn't upload",
      labelTapToRetry: 'tap to try again',
      filePosterHeight: 170,
      labelIdle: photos
        ? 'Drop photos or <span class="filepond--label-action">browse</span>'
        : 'Drop a demo video or <span class="filepond--label-action">browse</span>',
      files: files.map((f) => ({
        source: f.id,
        options: {
          type: 'local' as const,
          file: { name: photos ? 'Photo' : 'Demo video', size: 0, type: photos ? 'image/jpeg' : 'video/mp4' },
          metadata: photos ? { poster: f.url } : {},
        },
      })),
      server: {
        process: (_field, file, _metadata, load, error, progress, abort) => {
          const upload: Promise<UploadedImage> = (photos ? uploadImage : uploadVideo)(
            file as File,
            uploadUrl,
            (f) => progress(true, f, 1),
          )
          upload
            .then((done) => {
              urls.set(done.id, done.url)
              load(done.id)
            })
            .catch((e: unknown) => error(e instanceof Error ? e.message : "That didn't upload"))
          return { abort }
        },
        // Taking a file off only changes what's saved; the upload itself stays until nothing points at it.
        revert: (_id, load) => load(),
        remove: (_source, load) => load(),
      },
      onprocessfile: emit,
      onprocessfilestart: emit,
      onremovefile: emit,
      onreorderfiles: emit,
      onaddfile: emit,
      oninit: emit,
    })
  })

  onDestroy(() => pond?.destroy())
</script>

<div class="pond" class:photos={kind === 'photos'}>
  <input bind:this={input} type="file" />
</div>

<style>
  /* FilePond's grey panel, redrawn in the page's night and gold */
  .pond :global(.filepond--root) {
    margin: 0;
    font-family: inherit;
  }
  .pond :global(.filepond--panel-root) {
    border: 1px dashed color-mix(in oklab, #dab771 30%, transparent);
    border-radius: 18px;
    background: #0c1238;
  }
  .pond :global(.filepond--drop-label) {
    min-height: 88px;
    color: #a9b3df;
    font-size: 15px;
  }
  .pond.photos :global(.filepond--drop-label) {
    min-height: 110px;
  }
  .pond :global(.filepond--drop-label label) {
    line-height: 1.6;
  }
  .pond :global(.filepond--label-action) {
    color: #f7dda6;
    text-decoration-color: color-mix(in oklab, #f7dda6 50%, transparent);
  }
  .pond :global(.filepond--item-panel) {
    background: #141c55;
    border-radius: 12px;
  }
  .pond :global(.filepond--item) {
    border-radius: 12px;
  }
  .pond :global(.filepond--image-preview),
  .pond :global(.filepond--file-poster) {
    background: #11163f;
  }
  .pond :global(.filepond--file-poster-overlay),
  .pond :global(.filepond--image-preview-overlay) {
    color: rgb(7 11 42 / 0.9);
  }
  .pond :global([data-filepond-item-state='processing-complete'] .filepond--item-panel) {
    background: #1a3a2a;
  }
  .pond :global([data-filepond-item-state*='error'] .filepond--item-panel),
  .pond :global([data-filepond-item-state*='invalid'] .filepond--item-panel) {
    background: #5a1f24;
  }
  /* A saved file has no name or size worth showing (they're placeholders), and a photo shows itself. */
  .pond :global([data-filepond-item-state='idle'] .filepond--file-info-sub),
  .pond.photos :global([data-filepond-item-state='idle'] .filepond--file-info) {
    display: none;
  }
  .pond :global([data-cover])::after {
    content: 'Cover';
    position: absolute;
    left: 10px;
    bottom: 10px;
    z-index: 5;
    padding: 3px 9px;
    border-radius: 999px;
    background: #fcf9ef;
    color: #40455b;
    font-size: 12px;
    font-weight: 700;
    pointer-events: none;
  }
  /* two photos to a row, so the order reads at a glance */
  @media (min-width: 480px) {
    .pond.photos :global(.filepond--item) {
      width: calc(50% - 0.5em);
    }
  }
</style>

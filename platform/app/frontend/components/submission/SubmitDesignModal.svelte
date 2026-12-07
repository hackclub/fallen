<script lang="ts">
  import { router } from '@inertiajs/svelte'
  import Modal from '@/components/Modal.svelte'
  import ModalButton from '@/components/ModalButton.svelte'
  import ReadyStep, { promisesFor } from '@/components/submission/ReadyStep.svelte'
  import RepoStep from '@/components/submission/RepoStep.svelte'
  import ScreenshotsStep from '@/components/submission/ScreenshotsStep.svelte'
  import BomStep from '@/components/submission/BomStep.svelte'
  import ChecksStep from '@/components/submission/ChecksStep.svelte'
  import SendStep from '@/components/submission/SendStep.svelte'
  import { project as projectRoute, projectSubmissions, signIn } from '@/routes'
  import {
    checkRepository,
    clearDraft,
    itemPayload,
    itemProblem,
    loadDraft,
    saveDraft,
    type Check,
    type SubmitVerification,
  } from '@/lib/submission'
  import { recheckVerification } from '@/lib/verification'
  import type { Project, RepoSnapshot } from '@/types'

  // Sending a project for review, one step at a time: how far along it is and whether it needs funding, its
  // repository, screenshots, its bill of materials when it asks for funding, the checks, then a note and send. Everything typed is kept in the browser until it's sent, so
  // closing the popup halfway loses nothing. The server runs the checks again on send (Submission.submit).
  let {
    project,
    directUploadUrl,
    resubmission,
    designApproved,
    fundedBefore,
    needsAddress,
    verification,
    onClose,
  }: {
    project: Project
    directUploadUrl: string
    resubmission: boolean
    // The design is approved, so this is its build (Submission.submit). It can still ask for parts.
    designApproved: boolean
    // An approval has funded parts already, so the parts list is only what's still needed (Submission.funded?).
    fundedBefore: boolean
    // Hack Club Auth hasn't shared their address yet (User#needs_hca_address?). Signing in again asks for it, then
    // comes back here with the popup open; the draft below waits in the browser.
    needsAddress: boolean
    // Who on the team hasn't verified with Hack Club Auth yet (Project#unverified_teammates). `you` is where to do it
    // and whether what they sent is still being checked; "Check again" signs them in again, which picks up their
    // status there and then. Teammates are asked about in the background (RefreshVerificationJob).
    verification: SubmitVerification | null
    onClose: () => void
  } = $props()

  const names = (people: { name: string }[]) =>
    new Intl.ListFormat('en', { type: 'conjunction' }).format(people.map((person) => person.name))

  const shareAddressUrl = $derived(
    signIn({ query: { address: 1, return_to: `${projectRoute(project.id).url}#submit` } }).url,
  )

  const checkAgainUrl = $derived(
    signIn({ query: { return_to: `${projectRoute(project.id).url}#submit` } }).url,
  )

  let checking = $state(false)
  async function checkTeam(reloadFirst = true) {
    checking = true
    try {
      await recheckVerification(['submit_verification'], { reloadFirst })
    } finally {
      checking = false
    }
  }

  // The page load that opened this asked Hack Club Auth again; pick up the answer once it's in.
  // svelte-ignore state_referenced_locally
  if (verification) checkTeam(false)

  const STEPS = [
    { key: 'ready', title: 'Ready to submit?' },
    { key: 'repo', title: 'Your repository' },
    { key: 'screenshots', title: 'Show it off' },
    { key: 'bom', title: 'Bill of materials' },
    { key: 'checks', title: 'Checking everything' },
    { key: 'send', title: 'Send it in' },
  ] as const
  type StepKey = (typeof STEPS)[number]['key']

  // svelte-ignore state_referenced_locally
  let draft = $state(loadDraft(project.id, project.repo_url ?? ''))
  let step = $state(0)
  let checks = $state<Check[] | null>(null)
  let uploading = $state(false)
  let sending = $state(false)
  let errors = $state<Record<string, string>>({})

  $effect(() => saveDraft(project.id, $state.snapshot(draft)))

  // The parts list starts from the repo's bom.csv (BomStep fills an empty list by itself). When a check finds a
  // different repository, or the list came from a bom.csv that has since changed, offer to start the list over so it
  // fills from the new one. Rows may have been typed or fixed here, so it asks first, the way loading a CSV does. A
  // list made by hand stays on a re-check of the same repository.
  async function refreshRepo() {
    if (!draft.snapshot) return false
    try {
      const snapshot = await checkRepository(project.id, draft.snapshot.url)
      if (snapshot.status !== 'done') return false
      draft.snapshot = snapshot
      repoChecked(snapshot)
      return true
    } catch {
      return false
    }
  }

  function repoChecked(snapshot: RepoSnapshot) {
    const before = draft.bomRepo
    const csv = snapshot.bom_csv ?? ''
    draft.bomRepo = { url: snapshot.url, csv }
    if (!before || draft.items.length === 0) return

    const otherRepo = snapshot.url !== before.url
    const repoBomChanged = draft.bomCsv !== '' && draft.bomCsv === before.csv && csv !== before.csv
    if (!otherRepo && !repoBomChanged) return

    const why = otherRepo ? 'This is a different repository' : 'Your repo’s bom.csv has changed'
    if (confirm(`${why}. Start your ${draft.items.length}-row parts list over from it?`)) {
      draft.items = []
      draft.bomCsv = ''
    }
  }

  const steps = $derived(draft.funding ? STEPS : STEPS.filter((s) => s.key !== 'bom'))
  const current = $derived(steps[step])
  const blocker = $derived.by((): string | null => {
    switch (current.key) {
      case 'ready':
        if (draft.built === null) return 'Say where your project is at'
        if (draft.funding === null) return 'Say whether you need money for parts'
        return draft.ready.filter(Boolean).length < promisesFor(draft.built).length
          ? 'Tick every box when it’s true'
          : null
      case 'repo':
        if (draft.snapshot?.status !== 'done') return 'Check your repository first'
        return null
      case 'screenshots':
        if (uploading) return 'Waiting for the upload'
        return draft.screenshots.length === 0 ? 'Add at least one screenshot' : null
      case 'bom': {
        if (draft.items.length === 0) return 'Add the parts you need'
        const bad = draft.items.findIndex((item) => itemProblem(item))
        return bad >= 0 ? `Row ${bad + 1}: ${itemProblem(draft.items[bad])}` : null
      }
      case 'checks':
        if (!checks) return 'Running the checks'
        return checks.some((check) => check.status === 'fail') ? 'Fix what failed to continue' : null
      case 'send':
        if (draft.usedAi && !draft.aiUsage.trim()) return 'Say what you used AI for'
        return resubmission && !draft.note.trim() ? 'Say what you changed since the last review' : null
    }
  })

  function go(to: StepKey) {
    step = steps.findIndex((s) => s.key === to)
  }

  function back() {
    if (step === 0) onClose()
    else step -= 1
  }

  function next() {
    if (blocker) return
    if (current.key === 'send') send()
    else step += 1
  }

  function send() {
    sending = true
    errors = {}
    router.post(
      projectSubmissions(project.id).url,
      {
        submission: {
          snapshot_id: draft.snapshot?.id,
          without: draft.without,
          note: draft.note,
          used_ai: draft.usedAi,
          ai_usage: draft.usedAi ? draft.aiUsage : '',
          built: !!draft.built,
          funding: !!draft.funding,
          bom_csv: draft.funding ? draft.bomCsv : '',
          screenshots: draft.screenshots.map((s) => s.id),
          items: draft.funding ? draft.items.map(itemPayload) : [],
        },
      },
      {
        preserveScroll: true,
        onSuccess: () => {
          clearDraft(project.id)
          onClose()
        },
        onError: (e) => (errors = e as Record<string, string>),
        onFinish: () => (sending = false),
      },
    )
  }

  function escape(event: KeyboardEvent) {
    if (event.key !== 'Escape' || event.defaultPrevented) return
    if (step > 0) step -= 1
    else onClose()
  }
</script>

<svelte:window onkeydown={escape} />

{#if verification?.you}
  {@const you = verification.you}
  <Modal titleId="submit-design-title" title="Verify your identity" {onClose} class="max-w-lg">
    <div class="px-5 pt-2 pb-6 font-outfit md:px-9 md:pb-8">
      <p class="text-center text-sm text-ink-soft">
        {#if you.pending}
          Hack Club Auth is still checking your ID. You can submit once it's verified.
        {:else}
          Everyone on the team verifies their identity before submitting. Hack Club Auth will walk you through
          it. Come back here to submit once it's verified.
        {/if}
      </p>
      {#if verification.teammates.length}
        <p class="mt-3 text-center text-sm text-ink-soft">
          {names(verification.teammates)}
          {verification.teammates.length === 1 ? 'needs' : 'need'} to verify too.
        </p>
      {/if}
      <div class="mt-6 flex flex-col-reverse items-center justify-center gap-3 sm:flex-row">
        {#if you.pending}
          <ModalButton kind="cancel" onclick={onClose}>Not yet</ModalButton>
          <ModalButton kind="confirm" href={checkAgainUrl}>Check again</ModalButton>
        {:else}
          <ModalButton kind="cancel" href={checkAgainUrl}>I've verified</ModalButton>
          <ModalButton kind="confirm" href={you.url}>Verify identity</ModalButton>
        {/if}
      </div>
    </div>
  </Modal>
{:else if verification}
  <Modal titleId="submit-design-title" title="Waiting on your team" {onClose} class="max-w-lg">
    <div class="px-5 pt-2 pb-6 font-outfit md:px-9 md:pb-8">
      <p class="text-center text-sm text-ink-soft">
        Everyone on the team verifies their identity with Hack Club Auth before submitting.
        {names(verification.teammates)}
        {verification.teammates.length === 1 ? "hasn't" : "haven't"} yet.
      </p>
      <ul class="mt-4 flex flex-col gap-1 text-center text-sm">
        {#each verification.teammates as teammate (teammate.name)}
          <li>
            <span class="font-semibold">{teammate.name}</span>
            <span class="text-ink-soft">{teammate.pending ? 'ID being checked' : 'not started'}</span>
          </li>
        {/each}
      </ul>
      <div class="mt-6 flex flex-col-reverse items-center justify-center gap-3 sm:flex-row">
        <ModalButton kind="cancel" onclick={onClose}>Close</ModalButton>
        <ModalButton kind="confirm" disabled={checking} onclick={() => checkTeam()}
          >{checking ? 'Checking…' : 'Check again'}</ModalButton
        >
      </div>
    </div>
  </Modal>
{:else if needsAddress}
  <Modal titleId="submit-design-title" title="Your address" {onClose} class="max-w-lg">
    <div class="px-5 pt-2 pb-6 font-outfit md:px-9 md:pb-8">
      <p class="text-center text-sm text-ink-soft">
        If your project is approved, Hack Club needs your address on file. Hack Club Auth will ask you to
        share it, then bring you back here.
      </p>
      <div class="mt-6 flex flex-col-reverse items-center justify-center gap-3 sm:flex-row">
        <ModalButton kind="cancel" onclick={onClose}>Not yet</ModalButton>
        <ModalButton kind="confirm" href={shareAddressUrl}>Share address</ModalButton>
      </div>
    </div>
  </Modal>
{:else}
  <Modal
    titleId="submit-design-title"
    title={current.title}
    eyebrow="{step + 1}/{steps.length}"
    {onClose}
    class={current.key === 'bom' ? 'max-w-4xl' : 'max-w-2xl'}
  >
    <div class="flex max-h-[calc(90vh-130px)] flex-col font-outfit">
      <!-- Only the step scrolls; the Back/Next buttons below stay in view however short the window is. -->
      <div class="min-h-0 flex-1 overflow-x-hidden overflow-y-auto px-5 pt-2 md:px-9">
        <ol class="mb-5 flex items-center justify-center gap-1.5" aria-label="Steps">
          {#each steps as s, i (s.key)}
            <li>
              <button
                type="button"
                aria-label="{i + 1}. {s.title}"
                aria-current={i === step ? 'step' : undefined}
                disabled={i > step}
                onclick={() => (step = i)}
                class={[
                  'block h-2 rounded-full transition-all duration-300',
                  i === step
                    ? 'w-8 bg-[#1cb0f6]'
                    : i < step
                      ? 'w-2 cursor-pointer bg-ink/50 hover:bg-ink'
                      : 'w-2 bg-ink/15',
                ]}
              ></button>
            </li>
          {/each}
        </ol>

        {#if current.key === 'ready'}
          <ReadyStep
            bind:ready={draft.ready}
            bind:built={draft.built}
            bind:funding={draft.funding}
            {resubmission}
            {designApproved}
          />
        {:else if current.key === 'repo'}
          <RepoStep
            projectId={project.id}
            bind:url={draft.repoUrl}
            bind:snapshot={draft.snapshot}
            bind:checkedUrl={draft.checkedUrl}
            onChecked={repoChecked}
          />
        {:else if current.key === 'screenshots'}
          <ScreenshotsStep bind:screenshots={draft.screenshots} bind:uploading {directUploadUrl} />
        {:else if current.key === 'bom'}
          <BomStep
            bind:items={draft.items}
            bind:bomCsv={draft.bomCsv}
            snapshot={draft.snapshot}
            topUp={fundedBefore}
          />
        {:else if current.key === 'checks'}
          <ChecksStep
            projectId={project.id}
            {draft}
            bind:checks
            bind:without={draft.without}
            onFix={go}
            {refreshRepo}
          />
        {:else}
          <SendStep
            bind:note={draft.note}
            bind:usedAi={draft.usedAi}
            bind:aiUsage={draft.aiUsage}
            {draft}
            {checks}
            {resubmission}
            {errors}
          />
        {/if}
      </div>

      <div class="shrink-0 px-5 pt-5 pb-6 md:px-9 md:pb-8">
        <div class="flex flex-col-reverse items-center justify-center gap-3 sm:flex-row">
          <ModalButton kind="cancel" onclick={back}>{step === 0 ? 'Not yet' : 'Back'}</ModalButton>
          <ModalButton kind="confirm" onclick={next} disabled={!!blocker || sending}>
            {#if current.key === 'send'}
              {sending ? 'Sending...' : 'Submit for review'}
            {:else}
              Next
            {/if}
          </ModalButton>
        </div>
        {#if blocker}
          <p class="mt-2 text-center text-sm text-ink-soft" aria-live="polite">{blocker}</p>
        {/if}
      </div>
    </div>
  </Modal>
{/if}

<script lang="ts" module>
  const DESIGN_PROMISES = [
    'My design is finished, and I’ve done my best to make sure it’ll work.',
    'My repository has everything someone else would need to build it.',
    'It’s my own design. If I followed a guide, I changed it and made it my own.',
    'I’ve read the submission guidelines and believe my project is ready to submit.',
  ]
  const BUILD_PROMISES = ['It’s built and it works, and my screenshots show it.', ...DESIGN_PROMISES.slice(1)]

  export const promisesFor = (built: boolean | null) => (built ? BUILD_PROMISES : DESIGN_PROMISES)
</script>

<script lang="ts">
  import { docs } from '@/routes'

  // How far along the project is and whether it needs money for parts are two separate questions: a built project
  // can still ask for funding, and a design can ask for none. An approved design can come back for more parts, revised
  // or built.
  let {
    ready = $bindable(),
    built = $bindable(),
    funding = $bindable(),
    resubmission,
    designApproved,
  }: {
    ready: boolean[]
    built: boolean | null
    funding: boolean | null
    resubmission: boolean
    designApproved: boolean
  } = $props()

  const promises = $derived(promisesFor(built))

  function pickStage(value: boolean) {
    // The promises read differently for a build, so ticks made for the other one don't carry over.
    if (built !== value) ready = []
    built = value
  }
</script>

<p class="text-center text-sm text-ink-soft">
  {#if resubmission}
    Welcome back! A reviewer will look at it again, along with what they said last time.
  {:else if funding}
    A reviewer will read your journals and repo, then fund the parts you need.
  {:else}
    A reviewer will read your journals and repo.
  {/if}
  Most send-backs are things you can fix in five minutes, so please look over the
  <a
    href={docs.show({ page: 'submitting' }).url}
    target="_blank"
    class="font-semibold text-ink underline underline-offset-2">submission guidelines</a
  > first.
</p>

{@render choice(
  'Where’s your project at?',
  [
    { value: false, label: designApproved ? 'Still designing' : 'Designed, not built yet' },
    { value: true, label: 'Built and working' },
  ],
  built,
  pickStage,
)}

{@render choice(
  designApproved ? 'Do you need money for more parts?' : 'Do you need money for parts?',
  [
    { value: true, label: 'Yes' },
    { value: false, label: 'No' },
  ],
  funding,
  (value) => (funding = value),
)}

<fieldset class="mt-5">
  <legend class="mb-2 text-sm font-semibold text-ink">Is all of this true?</legend>
  <ul class="space-y-2">
    {#each promises as promise, i (promise)}
      <li>
        <label
          class={[
            'flex cursor-pointer items-start gap-3 rounded-xl border-2 px-3.5 py-3 text-sm transition-colors',
            ready[i] ? 'border-[#1cb0f6] bg-[#e8f7ff]' : 'border-paper-rim bg-[#fffdf8] hover:border-ink/25',
          ]}
        >
          <input
            type="checkbox"
            bind:checked={ready[i]}
            class="mt-0.5 size-4.5 shrink-0 rounded border-ink/30 text-[#1cb0f6] focus:ring-[#1cb0f6]"
          />
          <span class="text-ink">{promise}</span>
        </label>
      </li>
    {/each}
  </ul>
</fieldset>

{#snippet choice(
  legend: string,
  options: { value: boolean; label: string }[],
  selected: boolean | null,
  pick: (value: boolean) => void,
)}
  <fieldset class="mt-5">
    <legend class="mb-2 text-sm font-semibold text-ink">{legend}</legend>
    <div class="grid grid-cols-2 gap-2">
      {#each options as option (option.label)}
        <label
          class={[
            'flex cursor-pointer items-center gap-3 rounded-xl border-2 px-3.5 py-3 text-sm transition-colors',
            selected === option.value
              ? 'border-[#1cb0f6] bg-[#e8f7ff]'
              : 'border-paper-rim bg-[#fffdf8] hover:border-ink/25',
          ]}
        >
          <input
            type="radio"
            name={legend}
            checked={selected === option.value}
            onchange={() => pick(option.value)}
            class="size-4 shrink-0 border-ink/30 text-[#1cb0f6] focus:ring-[#1cb0f6]"
          />
          <span class="text-ink">{option.label}</span>
        </label>
      {/each}
    </div>
  </fieldset>
{/snippet}

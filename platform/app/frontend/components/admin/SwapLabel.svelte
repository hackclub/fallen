<script lang="ts">
  import type { Snippet } from 'svelte'

  // A button label that changes (Copy, Copied): both sit in the same grid cell and the one not showing is hidden, so
  // the button keeps the width of the longer one instead of resizing under the pointer.
  let { on, active, idle }: { on: boolean; active: Snippet; idle: Snippet } = $props()

  const cell = 'col-start-1 row-start-1 inline-flex items-center justify-center gap-[inherit]'
</script>

<span class="inline-grid gap-[inherit]">
  <span class={[cell, !on && 'invisible']} aria-hidden={!on}>{@render active()}</span>
  <span class={[cell, on && 'invisible']} aria-hidden={on}>{@render idle()}</span>
</span>

<script lang="ts">
  import BellRing from '@lucide/svelte/icons/bell-ring'
  import Link from '@/components/Link.svelte'
  import { reviewSubmission } from '@/routes'
  import type { ReviewQueueRow } from '@/types'

  let { row }: { row: ReviewQueueRow } = $props()
</script>

<Link href={reviewSubmission(row.id)} class="group flex items-center gap-2">
  <span class="font-medium group-hover:underline">{row.project_title}</span>
  {#if row.bumped}
    <!-- Its team asked for it to be looked at soon (FlightCheck). -->
    <span title="Bumped: they're coming to Shenzhen and waiting on this review" class="text-amber-500">
      <BellRing class="size-3.5" aria-label="Bumped" />
    </span>
  {/if}
  {#if row.booked}
    <span
      title="Someone on this project told the flight check their travel to China is booked"
      class="rounded bg-emerald-100 px-1.5 py-0.5 text-[10px] font-medium text-emerald-800 dark:bg-emerald-950 dark:text-emerald-300"
      >Booked</span
    >
  {/if}
  {#if row.resubmission}
    <span
      class="rounded bg-sky-100 px-1.5 py-0.5 text-[10px] font-medium text-sky-700 dark:bg-sky-950 dark:text-sky-300"
      >Resubmitted</span
    >
  {/if}
  {#if row.sent_back_by}
    <span
      class="rounded bg-amber-100 px-1.5 py-0.5 text-[10px] font-medium text-amber-800 dark:bg-amber-950 dark:text-amber-300"
      >Sent back by {row.sent_back_by.name}</span
    >
  {/if}
  {#if row.flagged}
    <span
      class="rounded bg-red-100 px-1.5 py-0.5 text-[10px] font-medium text-red-700 dark:bg-red-950 dark:text-red-400"
      >Flagged</span
    >
  {/if}
</Link>

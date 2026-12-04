<script lang="ts">
  import type { AdminGrantPayout } from '@/types'

  let { payout }: { payout: AdminGrantPayout } = $props()
</script>

<div class="flex min-w-0 items-center gap-2.5" title={payout.email}>
  <img src={payout.recipient.avatar} alt="" class="size-7 shrink-0 rounded-full bg-muted object-cover" />
  <div class="min-w-0">
    <div class="truncate font-medium">{payout.recipient.name}</div>
    <div class="truncate text-xs text-muted-foreground">{payout.project_title}</div>
  </div>
</div>

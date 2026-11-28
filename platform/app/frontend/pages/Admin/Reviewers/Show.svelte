<script lang="ts" module>
  export { default as layout } from '@/layouts/AdminLayout.svelte'
</script>

<script lang="ts">
  import Link from '@/components/Link.svelte'
  import * as Card from '@/components/admin/ui/card'
  import * as Table from '@/components/admin/ui/table'
  import * as ToggleGroup from '@/components/admin/ui/toggle-group'
  import Deferred from '@/components/Deferred.svelte'
  import Skeleton from '@/components/Skeleton.svelte'
  import { formatCount, formatDateTime, timeAgo } from '@/lib/format'
  import { adminSignOffs, adminUser } from '@/routes'
  import type { AdminReviewer } from '@/types'

  type Period = 'recent' | 'all'

  let {
    recent_days,
    lately_days,
    reviewers,
  }: { recent_days: number; lately_days: number; reviewers?: AdminReviewer[] } = $props()

  let period = $state<Period>('recent')

  // Busiest first. Everyone who has ever reviewed stays on the list, so someone gone quiet shows by their last review.
  const rows = $derived(
    [...(reviewers ?? [])].sort(
      (a, b) => b.reviews[period] - a.reviews[period] || a.name.localeCompare(b.name),
    ),
  )
  const totalReviews = $derived(rows.reduce((sum, reviewer) => sum + reviewer.reviews[period], 0))
  const totalLately = $derived(rows.reduce((sum, reviewer) => sum + reviewer.reviews.lately, 0))
  const lastAt = $derived(
    rows.reduce<string | null>((latest, reviewer) => {
      const at = reviewer.reviews.last_at
      return at && (!latest || at > latest) ? at : latest
    }, null),
  )
  const totalWaiting = $derived(rows.reduce((sum, reviewer) => sum + reviewer.awaiting_sign_off, 0))
</script>

{#snippet last(at: string | null)}
  {#if at}<span title={formatDateTime(at)}>{timeAgo(at)}</span>{:else}Never{/if}
{/snippet}

<svelte:head><title>Reviewers · Fallen Admin</title></svelte:head>

<div class="mb-6 flex flex-wrap items-end justify-between gap-4">
  <div>
    <h1 class="text-2xl font-semibold tracking-tight">Reviewers</h1>
    <p class="text-sm text-muted-foreground">Every 10 reviews = 1 item from the SOMD</p>
  </div>
  <ToggleGroup.Root
    type="single"
    variant="outline"
    size="sm"
    value={period}
    onValueChange={(value) => value && (period = value as Period)}
  >
    <ToggleGroup.Item value="recent" class="px-3">Last {recent_days} days</ToggleGroup.Item>
    <ToggleGroup.Item value="all" class="px-3">All time</ToggleGroup.Item>
  </ToggleGroup.Root>
</div>

<Card.Root>
  <Card.Content>
    <Deferred data="reviewers">
      {#snippet fallback()}<Skeleton class="h-40 w-full rounded-md" />{/snippet}
      {#if rows.length === 0}
        <p class="py-6 text-center text-sm text-muted-foreground">No reviews yet.</p>
      {:else}
        <Table.Root>
          <Table.Header>
            <Table.Row>
              <Table.Head>Reviewer</Table.Head>
              <Table.Head class="text-right">Reviews</Table.Head>
              <Table.Head class="text-right">Last {lately_days} days</Table.Head>
              <Table.Head class="text-right">Last review</Table.Head>
              <Table.Head class="text-right">
                <Link href={adminSignOffs.index()} class="hover:underline">Waiting for sign-off</Link>
              </Table.Head>
            </Table.Row>
          </Table.Header>
          <Table.Body>
            {#each rows as reviewer (reviewer.id)}
              <Table.Row>
                <Table.Cell>
                  <Link
                    href={adminUser(reviewer.id)}
                    prefetch
                    cacheFor="30s"
                    class="flex items-center gap-2.5 font-medium hover:underline"
                  >
                    <img
                      src={reviewer.avatar}
                      alt=""
                      class="size-7 shrink-0 rounded-full bg-muted object-cover"
                    />
                    {reviewer.name}
                  </Link>
                </Table.Cell>
                <Table.Cell class="text-right font-semibold tabular-nums">
                  {formatCount(reviewer.reviews[period])}
                </Table.Cell>
                <Table.Cell class="text-right tabular-nums">{formatCount(reviewer.reviews.lately)}</Table.Cell
                >
                <Table.Cell class="text-right text-muted-foreground">
                  {@render last(reviewer.reviews.last_at)}
                </Table.Cell>
                <Table.Cell class="text-right tabular-nums">
                  {#if reviewer.awaiting_sign_off > 0}
                    <span class="font-medium text-amber-600 dark:text-amber-400">
                      {formatCount(reviewer.awaiting_sign_off)}
                    </span>
                  {:else}
                    <span class="text-muted-foreground">0</span>
                  {/if}
                </Table.Cell>
              </Table.Row>
            {/each}
          </Table.Body>
          <Table.Footer>
            <Table.Row>
              <Table.Cell class="font-medium">Everyone</Table.Cell>
              <Table.Cell class="text-right font-semibold tabular-nums"
                >{formatCount(totalReviews)}</Table.Cell
              >
              <Table.Cell class="text-right tabular-nums">{formatCount(totalLately)}</Table.Cell>
              <Table.Cell class="text-right text-muted-foreground">{@render last(lastAt)}</Table.Cell>
              <Table.Cell
                class="text-right font-medium tabular-nums {totalWaiting > 0
                  ? 'text-amber-600 dark:text-amber-400'
                  : 'text-muted-foreground'}"
              >
                {formatCount(totalWaiting)}
              </Table.Cell>
            </Table.Row>
          </Table.Footer>
        </Table.Root>
      {/if}
    </Deferred>
  </Card.Content>
</Card.Root>

<script lang="ts">
  import Skeleton from '@/components/Skeleton.svelte'
  import * as Table from '@/components/admin/ui/table'

  // Stands in for DataTable while deferred rows load. Same shell, so nothing shifts when they arrive.
  // `avatar` matches a first column with an avatar, a name and a second line.
  let {
    headers,
    rows = 10,
    avatar = false,
  }: { headers: string[]; rows?: number; avatar?: boolean } = $props()
</script>

<div>
  <div class="overflow-hidden t-table">
    <!-- fixed layout: in auto layout the bars' percentage widths feed back into the column widths, which settle a
         frame after the first paint -->
    <Table.Root class="table-fixed">
      <Table.Header>
        <Table.Row>
          <!-- the first column is usually the name, so it gets more room -->
          {#each headers as header, c (header)}<Table.Head class={[c === 0 && 'w-2/5', 'truncate']}
              >{header}</Table.Head
            >{/each}
        </Table.Row>
      </Table.Header>
      <Table.Body>
        {#each { length: rows }, r (r)}
          <Table.Row>
            {#each headers as header, c (header)}
              <Table.Cell class="overflow-hidden">
                {#if avatar && c === 0}
                  <div class="flex items-center gap-2.5">
                    <Skeleton class="size-7 shrink-0 rounded-full" />
                    <div class="space-y-2">
                      <Skeleton class="h-4 w-28 rounded-md" />
                      <Skeleton class="h-3 w-36 rounded-md" />
                    </div>
                  </div>
                {:else}
                  <div class="flex h-5 items-center">
                    <Skeleton class="h-4 rounded-md" style="width: {55 + ((r * 7 + c * 13) % 40)}%" />
                  </div>
                {/if}
              </Table.Cell>
            {/each}
          </Table.Row>
        {/each}
      </Table.Body>
    </Table.Root>
  </div>
  <div class="pt-4"><Skeleton class="h-4 w-32 rounded-md" /></div>
</div>

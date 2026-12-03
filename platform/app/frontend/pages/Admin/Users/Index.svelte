<script lang="ts" module>
  export { default as layout } from '@/layouts/AdminLayout.svelte'
</script>

<script lang="ts">
  import { page } from '@inertiajs/svelte'
  import { lastKnown } from '@/lib/lastKnown'
  import DataTable from '@/components/admin/DataTable.svelte'
  import DataTableSkeleton from '@/components/admin/DataTableSkeleton.svelte'
  import ListToolbar from '@/components/admin/ListToolbar.svelte'
  import Morph from '@/components/admin/Morph.svelte'
  import { Badge } from '@/components/admin/ui/badge'
  import Deferred from '@/components/Deferred.svelte'
  import Skeleton from '@/components/Skeleton.svelte'
  import { userColumns } from '@/lib/adminColumns'
  import { adminUsers } from '@/routes'
  import type { AdminUser, Pagy } from '@/types'

  let {
    users,
    pagy,
    total_count: freshTotal,
    query,
    include_deleted,
  }: {
    users?: AdminUser[]
    pagy?: Pagy
    total_count?: number
    query: string
    include_deleted: boolean
  } = $props()

  // The last count for this same search until this visit's arrives, so it doesn't blank and roll in again
  const total_count = $derived(lastKnown(`Admin/Users total ${page.url}`, freshTotal))
</script>

<svelte:head><title>Users · Fallen Admin</title></svelte:head>

<div class="mb-4 flex items-center gap-2">
  <h1 class="text-2xl font-semibold tracking-tight">Users</h1>
  <Badge variant="secondary" class="text-sm">
    {#if total_count == null}<Skeleton class="h-4 w-8 rounded-md" />{:else}<Morph
        text={total_count}
        id="Admin/Users total"
      />{/if}
  </Badge>
</div>

<ListToolbar
  url={adminUsers.index().url}
  {query}
  includeDeleted={include_deleted}
  reload={['users']}
  placeholder="Search name, email, Slack ID"
  deletedLabel="Show deleted users"
/>

<Deferred data={['users', 'pagy']}>
  {#snippet fallback()}
    <DataTableSkeleton headers={['User', 'Pronouns', 'Slack ID', 'Roles', 'Last seen', 'Joined']} avatar />
  {/snippet}
  <DataTable columns={userColumns} data={users ?? []} {pagy} noun="users" />
</Deferred>

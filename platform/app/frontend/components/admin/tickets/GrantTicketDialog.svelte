<script lang="ts">
  import { router } from '@inertiajs/svelte'
  import LoaderCircle from '@lucide/svelte/icons/loader-circle'
  import Search from '@lucide/svelte/icons/search'
  import X from '@lucide/svelte/icons/x'
  import { Badge } from '@/components/admin/ui/badge'
  import { Button } from '@/components/admin/ui/button'
  import * as Command from '@/components/admin/ui/command'
  import * as Dialog from '@/components/admin/ui/dialog'
  import { Label } from '@/components/admin/ui/label'
  import { Textarea } from '@/components/admin/ui/textarea'
  import { formatCount } from '@/lib/format'
  import { adminTicketClaims } from '@/routes'

  export type PersonMatch = {
    id: string
    name: string
    avatar: string
    email: string
    xp: number
    claim: 'pending' | 'approved' | 'rejected' | null
    granted: boolean
  }

  // Lets someone qualify whatever their XP or projects (TicketGrant.grant!), with a memo saying why; they claim from
  // their home page and owe the rest like anyone else. People are
  // found by name, email or Slack ID through the page's optional `person_matches` prop.
  let { open = $bindable(), matches }: { open: boolean; matches: PersonMatch[] | undefined } = $props()

  let query = $state('')
  let searched = $state('')
  let loading = $state(false)
  let person = $state<PersonMatch>()
  let memo = $state('')
  let saving = $state(false)
  let error = $state<string>()
  let input = $state<HTMLInputElement | null>(null)
  let memoField = $state<HTMLTextAreaElement | null>(null)
  let timer: ReturnType<typeof setTimeout> | undefined

  const results = $derived(query.trim() && searched === query.trim() ? (matches ?? []) : [])

  function search() {
    clearTimeout(timer)
    const q = query.trim()
    if (!q) return
    timer = setTimeout(() => {
      router.reload({
        only: ['person_matches'],
        data: { person_query: q },
        onStart: () => (loading = true),
        onSuccess: () => (searched = q),
        onFinish: () => (loading = false),
      })
    }, 200)
  }

  function pick(match: PersonMatch) {
    person = match
    error = undefined
    setTimeout(() => memoField?.focus())
  }

  function reset() {
    person = undefined
    query = ''
    searched = ''
    memo = ''
    error = undefined
  }

  function change() {
    person = undefined
    error = undefined
    setTimeout(() => input?.focus())
  }

  function submit(event: SubmitEvent) {
    event.preventDefault()
    if (!person || !memo.trim()) return
    router.post(
      adminTicketClaims.create(),
      { grant: { user: person.id, memo } },
      {
        preserveScroll: true,
        onStart: () => (saving = true),
        onFinish: () => (saving = false),
        onSuccess: () => {
          open = false
          reset()
        },
        onError: (errors: Record<string, string>) =>
          (error = errors.memo ?? 'The ticket could not be granted.'),
      },
    )
  }

  const blocked = (match: PersonMatch) => match.granted || match.claim === 'approved'
  const status = (match: PersonMatch) =>
    match.claim ? CLAIM_LABEL[match.claim] : match.granted ? 'Already granted' : null

  const CLAIM_LABEL = { pending: 'Claim waiting', approved: 'Has a ticket', rejected: 'Claim rejected' }
</script>

<Dialog.Root bind:open onOpenChange={(next) => !next && reset()}>
  <Dialog.Content class="sm:max-w-md" onOpenAutoFocus={(event) => (event.preventDefault(), input?.focus())}>
    <form onsubmit={submit} class="contents">
      <Dialog.Header>
        <Dialog.Title>Grant a ticket</Dialog.Title>
        <Dialog.Description>
          Their qualifying line drops to 0 and they don't need an approved project. They claim it from their
          home page themselves and still owe 1000 approved XP and a build, like anyone else.
        </Dialog.Description>
      </Dialog.Header>

      {#if person}
        <div class="flex items-center gap-3 rounded-lg border border-border p-3">
          <img
            width="40"
            height="40"
            src={person.avatar}
            alt=""
            class="size-10 shrink-0 rounded-full bg-muted object-cover"
          />
          <div class="min-w-0 flex-1">
            <p class="truncate text-sm font-medium">{person.name}</p>
            <p class="truncate text-xs text-muted-foreground">{person.email} · {formatCount(person.xp)} XP</p>
          </div>
          {#if status(person)}
            <Badge variant={blocked(person) ? 'default' : 'secondary'}>{status(person)}</Badge>
          {/if}
          <Button type="button" variant="ghost" size="icon" class="size-7 shrink-0" onclick={change}>
            <X />
            <span class="sr-only">Pick someone else</span>
          </Button>
        </div>

        <div class="grid gap-1.5">
          <Label for="grant-memo">Memo</Label>
          <Textarea
            id="grant-memo"
            bind:ref={memoField}
            bind:value={memo}
            rows={3}
            placeholder="Why they can come. Staff only."
          />
        </div>
      {:else}
        <Command.Root shouldFilter={false} class="rounded-lg border border-border">
          <div class="relative">
            <Search
              class="pointer-events-none absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted-foreground"
            />
            <Command.Input
              bind:ref={input}
              bind:value={query}
              oninput={search}
              placeholder="Name, email or Slack ID"
              class="pl-6"
            />
            {#if loading}
              <LoaderCircle
                class="absolute top-1/2 right-3 size-4 -translate-y-1/2 animate-spin text-muted-foreground"
              />
            {/if}
          </div>
          <Command.List class="max-h-72">
            {#if query.trim() && searched === query.trim() && !loading}
              <Command.Empty>No one found.</Command.Empty>
            {/if}
            {#each results as match (match.id)}
              <Command.Item value={match.id} onSelect={() => pick(match)} class="gap-2.5">
                <img
                  width="28"
                  height="28"
                  src={match.avatar}
                  alt=""
                  class="size-7 shrink-0 rounded-full bg-muted object-cover"
                />
                <span class="min-w-0 flex-1">
                  <span class="block truncate text-sm">{match.name}</span>
                  <span class="block truncate text-xs text-muted-foreground">{match.email}</span>
                </span>
                <span class="shrink-0 text-right text-xs text-muted-foreground">
                  {formatCount(match.xp)} XP
                  {#if status(match)}<span class="block">{status(match)}</span>{/if}
                </span>
              </Command.Item>
            {/each}
          </Command.List>
        </Command.Root>
      {/if}

      {#if error}<p class="text-sm text-destructive">{error}</p>{/if}

      <Dialog.Footer>
        <Button type="button" variant="outline" onclick={() => (open = false)}>Cancel</Button>
        <Button type="submit" disabled={!person || !memo.trim() || saving || blocked(person)}>
          {saving ? 'Granting...' : 'Grant ticket'}
        </Button>
      </Dialog.Footer>
    </form>
  </Dialog.Content>
</Dialog.Root>

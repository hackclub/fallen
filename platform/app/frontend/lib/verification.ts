import { router } from '@inertiajs/svelte'

// How long RefreshVerificationJob usually takes to hear back from Hack Club Auth after a reload queues it.
const JOB_WAIT_MS = 2500

const reload = (only: string[]) =>
  new Promise<void>((resolve) => router.reload({ only, onFinish: () => resolve() }))

// Asks the server for `only` again, which queues a fresh look at Hack Club Auth (RefreshVerificationJob.ask_for), then
// once more after that has had time to land, so a status that just changed shows up without a second click.
export async function recheckVerification(only: string[], { reloadFirst = true } = {}) {
  if (reloadFirst) await reload(only)
  await new Promise((resolve) => setTimeout(resolve, JOB_WAIT_MS))
  await reload(only)
}

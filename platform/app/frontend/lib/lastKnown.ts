// The last value a deferred prop had under `key`, for the moment after a visit when it's undefined again until its
// second request lands. Switching tabs is a new visit, so without this a page's counts blank out and come back on
// every switch; with it they stay up and change in place if they moved. Kept for the tab's life, in memory only.
const values = new Map<string, unknown>()

export function lastKnown<T>(key: string, value: T | undefined): T | undefined {
  if (value !== undefined) values.set(key, value)
  return value === undefined ? (values.get(key) as T | undefined) : value
}

import { getContext, setContext } from 'svelte'

// The props a Deferred block shows, for what's inside it to reload by.
const KEY = Symbol('deferred-props')

export const deferredProps = {
  set: (keys: () => string[]) => setContext(KEY, keys),
  get: () => getContext<(() => string[]) | undefined>(KEY),
}

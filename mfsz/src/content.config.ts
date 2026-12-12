import { defineCollection } from 'astro:content'
import { glob } from 'astro/loaders'
import { z } from 'astro/zod'
import { CATEGORIES } from './lib/categories'

// Every piece of text on a project comes in both languages.
const text = z.object({ en: z.string().min(1), zh: z.string().min(1) })

// One folder per project: a project.yaml beside its photos, and the folder name is the URL. Makers write theirs in
// Fallen, and scripts/pull-entries.mjs writes those into src/content/pulled before a build; src/content/projects is for
// any written by hand.
const projects = defineCollection({
  loader: glob({
    pattern: '{projects,pulled}/*/project.yaml',
    base: './src/content',
    generateId: ({ entry }) => entry.split('/')[1],
  }),
  schema: ({ image }) =>
    z.object({
      // Fallen numbers each one, oldest first; /<number> (the printed QR codes) opens it. A hand-written one has none.
      number: z.number().int().positive().optional(),
      // Staff give each one a booth in Fallen's admin; until then it has none.
      booth: z.string().regex(/^[A-Z0-9]{1,4}$/, 'like "1" or "A"').optional(),
      category: z.enum(Object.keys(CATEGORIES) as [keyof typeof CATEGORIES, ...(keyof typeof CATEGORIES)[]]),
      title: text,
      tagline: text,
      story: text,
      // First names only: these are teenagers.
      makers: z.array(z.object({ name: z.string().min(1), country: z.string().length(2) })).min(1),
      photos: z.array(image()).min(1),
      // contain for a render on a transparent background, so it isn't cropped to the card's shape
      fit: z.enum(['cover', 'contain']).default('cover'),
      built_with: z.array(z.string()).default([]),
      link: z.url({ protocol: /^https?$/ }).optional(),
      // A demo clip in public/videos (scripts/pull-entries.mjs), served from the site itself: YouTube is blocked in China.
      video: z.string().startsWith('/videos/').optional(),
    }),
})

export const collections = { projects }

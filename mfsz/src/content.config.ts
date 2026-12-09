import { defineCollection } from 'astro:content'
import { glob } from 'astro/loaders'
import { z } from 'astro/zod'
import { CATEGORIES } from './lib/categories'

// Every piece of text on a project comes in both languages.
const text = z.object({ en: z.string().min(1), zh: z.string().min(1) })

// One folder per project in src/content/projects: a project.yaml beside its photos. The folder name is the URL.
const projects = defineCollection({
  loader: glob({
    pattern: '*/project.yaml',
    base: './src/content/projects',
    generateId: ({ entry }) => entry.split('/')[0],
  }),
  schema: ({ image }) =>
    z.object({
      // Placeholder content for designing the page. The build refuses to ship it (scripts/check-samples).
      sample: z.boolean().default(false),
      table: z.string().regex(/^[A-Z]?\d{1,3}$/, 'like "07" or "B12"'),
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
      ask: z.array(text).default([]),
      link: z.url().optional(),
    }),
})

export const collections = { projects }

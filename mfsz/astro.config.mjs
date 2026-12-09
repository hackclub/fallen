import { defineConfig } from 'astro/config'
import { subset } from './scripts/subset-fonts.mjs'

// Cuts Noto Serif SC down to the Chinese the site uses: before a build, and in dev each time a source file changes.
const chineseFont = {
  name: 'chinese-font-subset',
  hooks: {
    'astro:config:setup': async () => {
      await subset()
    },
    'astro:server:setup': ({ server }) => {
      let timer
      server.watcher.on('change', (file) => {
        if (!/\/src\/.*\.(astro|ts|yaml|md)$/.test(file) || file.endsWith('fonts.json')) return
        clearTimeout(timer)
        timer = setTimeout(() => subset().catch(console.error), 300)
      })
    },
  },
}

// A static site: everything it needs is built into dist/ and served from one origin, so nothing waits on a server
// that's blocked or slow from mainland China (Google Fonts, YouTube, GitHub's CDNs).
export default defineConfig({
  site: 'https://mfsz.hackclub.com',
  integrations: [chineseFont],
  trailingSlash: 'always',
  build: { inlineStylesheets: 'always' },
  // A photo bigger than this isn't resized (scripts/pull-entries.mjs skips it first): one huge image mustn't take the
  // container's memory.
  image: { responsiveStyles: false, service: { entrypoint: 'astro/assets/services/sharp', config: { limitInputPixels: 50_000_000 } } },
  devToolbar: { enabled: false },
})

// The hero is seven layers that drift apart with the cursor on a desktop. A phone has no cursor, so it gets them
// already stacked into one image: one request instead of seven. Run again if the hero art changes.
import sharp from 'sharp'

const dir = 'src/assets/hero'
const layers = ['building-1', 'building-6', 'building-2', 'building-4', 'building-5', 'building-7', 'flowers']
await sharp(`${dir}/starry-bg.webp`)
  .composite(layers.map((name) => ({ input: `${dir}/${name}.webp` })))
  .webp({ quality: 82, effort: 6 })
  .toFile(`${dir}/flat.webp`)
console.log('wrote', `${dir}/flat.webp`)

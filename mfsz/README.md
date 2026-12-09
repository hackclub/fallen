# mfsz

The gallery behind `hack.club/mfsz`, on the banners at Maker Faire Shenzhen: every project Fallen brought, in
Chinese and English. Static Astro, served from `mfsz.hackclub.com`.

Nothing on it loads from Google, GitHub or any other host that is blocked or slow in mainland China. Fonts and images
are built into `dist/`, and the Chinese heading font is cut down to the characters the site uses.

```sh
npm install
npm run dev      # http://localhost:4321
npm run build    # dist/
```

## Adding a project

One folder per project in `src/content/projects/`. The folder name is its URL (`/p/<folder>/`).

```yaml
# src/content/projects/glowpad/project.yaml
table: "01"
category: keyboard # wearable, keyboard, audio, display, robot, game, tool, art, other
title: { en: Glowpad, zh: 发光小键盘 }
tagline:
  en: One sentence about what it does.
  zh: 一句话介绍。
makers: [{ name: Mira, country: SG }] # first names only, ISO country codes
photos: [./1.jpg, ./2.jpg] # the first is the cover; add fit: contain for a render on a transparent background
built_with: [RP2040, KiCad]
ask: # questions a visitor can show the maker
  - { en: Which app gets which colour?, zh: 每个软件对应什么颜色？ }
story:
  en: |
    A paragraph or two. Blank lines split paragraphs.
  zh: |
    一两段话。
link: https://github.com/... # optional
```

The projects in there now have `sample: true`. They're placeholders for the design, and `npm run build` fails until
they're gone. `ALLOW_SAMPLES=1 npm run build` builds anyway, for a preview.

A country without a line on the map gets a build warning; add its centre to `CENTROIDS` in `src/lib/countries.ts`.

## Table QR codes

`/t/07/` (or `/t/7/`) goes to whatever is on table 07, so a code printed for a table doesn't need the project's name.

## Deploy

`Dockerfile` builds the site and serves it with nginx on port 80, health check `GET /up`. Build arg
`ALLOW_SAMPLES=1` for a preview.

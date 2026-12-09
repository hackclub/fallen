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

## Projects

Makers write their own at fallen.hackclub.com/faire once they've qualified for the trip, in English and Chinese, with
a Translate button. Staff set booths and hide entries at /admin/faire. Each save asks Orchard to rebuild this site
(`MFSZ_DEPLOY_HOOK` on Fallen), and the build pulls every published entry into `src/content/pulled/` (gitignored)
with `npm run pull`, photos included, so nothing loads from Fallen in a visitor's browser.

A project can also be written by hand as a folder in `src/content/projects/`, in the same shape `npm run pull`
writes (see a pulled `project.yaml`). The folder name is its URL, `/p/<folder>/`.

The gallery shows a button to write an entry only to visitors signed in to Fallen (`/api/faire/me`).

A country without a line on the map gets a build warning; add its centre to `CENTROIDS` in `src/lib/countries.ts`.

## Deploy

`Dockerfile` pulls the entries, builds the site and serves it with nginx on port 80, health check `GET /up`.

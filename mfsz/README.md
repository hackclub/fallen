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
a Translate button. Staff set booths and hide entries at /admin/faire. The site pulls every published entry, photos included, into
`src/content/pulled/` (gitignored, `npm run pull`) and builds from it, so nothing loads from Fallen in a visitor's
browser. In production `scripts/serve.sh` checks Fallen's feed every minute and rebuilds when it has changed.

A project can also be written by hand as a folder in `src/content/projects/`, in the same shape `npm run pull`
writes (see a pulled `project.yaml`). The folder name is its URL, `/p/<folder>/`.

The QR codes printed for the fair go to `/1` to `/50`. Fallen numbers the published entries oldest first, and `/<n>`
opens the one with that number, or the gallery if none has it yet. Hiding or deleting an entry moves every newer one
down a number.

A country without a line on the map gets a build warning; add its centre to `CENTROIDS` in `src/lib/countries.ts`.

## Deploy

`Dockerfile` builds the site with whatever entries Fallen has, then `scripts/serve.sh` serves it with nginx on port 80
(health check `GET /up`) and rebuilds it in place whenever the entries change. It needs about 1 GB of memory for a
build.

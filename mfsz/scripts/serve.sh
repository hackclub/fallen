#!/bin/sh
# The container's entrypoint. nginx serves the site built into the image straight away; then every minute this asks
# Fallen for the makers' entries (scripts/pull-entries.mjs), and when they've changed it builds the site again beside
# the live one and swaps it in. Hashed assets from the build before are kept, so a page a phone already has still
# finds its files. If Fallen can't be reached or a build fails, the site that's up stays up.
set -u
FEED="${FALLEN_URL:-https://fallen.hackclub.com}/api/faire/entries"
SITE=/srv/site
cd /app

nginx -g 'daemon on;'
last=$(cat "$SITE/feed.sha" 2>/dev/null || true)

while true; do
  sleep 60
  if ! wget -q -T 20 -O /tmp/entries.json "$FEED"; then continue; fi
  sha=$(sha256sum /tmp/entries.json | cut -d' ' -f1)
  [ "$sha" = "$last" ] && continue

  next="$SITE/build-$(date +%s)"
  if node scripts/pull-entries.mjs /tmp/entries.json && npm run build --silent && cp -r dist "$next"; then
    cp -rn "$SITE/current/_astro/." "$next/_astro/" 2>/dev/null || true
    previous=$(readlink "$SITE/current")
    ln -sfn "$next" "$SITE/current.tmp" && mv -T "$SITE/current.tmp" "$SITE/current"
    [ -n "$previous" ] && [ "$previous" != "$next" ] && rm -rf "$previous"
    last=$sha
    echo "[mfsz] rebuilt with the latest entries"
  else
    rm -rf "$next"
    echo "[mfsz] rebuild failed; still serving the last build"
  fi
done

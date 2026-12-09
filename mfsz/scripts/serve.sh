#!/bin/sh
# The container's entrypoint. nginx serves the site built into the image straight away; then every minute this asks
# Fallen for the makers' entries (scripts/pull-entries.mjs), and when they've changed it builds the site again beside
# the live one and swaps it in. The last build's scripts and stylesheets are kept, so a page a phone already has still
# finds them; its images are not, so a hidden or deleted entry's photos go with it. If Fallen can't be reached or a
# build fails, the site that's up stays up, and a failed build is tried again only when the entries change or half an
# hour has passed.
set -u
FEED="${FALLEN_URL:-https://fallen.hackclub.com}/api/faire/entries"
SITE=/srv/site
RETRY_AFTER=1800
cd /app

nginx -g 'daemon on;'
last=$(cat "$SITE/feed.sha" 2>/dev/null || true)
failed_at=0

while true; do
  sleep 60
  if ! wget -q -T 20 -O /tmp/entries.json "$FEED"; then continue; fi
  sha=$(sha256sum /tmp/entries.json | cut -d' ' -f1)
  [ "$sha" = "$last" ] && continue
  if [ "$failed_at" -gt 0 ] && [ "$sha" = "${failed_sha:-}" ] && [ $(( $(date +%s) - failed_at )) -lt "$RETRY_AFTER" ]; then continue; fi

  next="$SITE/build-$(date +%s)"
  if node scripts/pull-entries.mjs /tmp/entries.json && npm run build --silent && cp -r dist "$next"; then
    mkdir -p "$next/_astro"
    find "$SITE/current/_astro" -maxdepth 1 -type f \( -name '*.js' -o -name '*.css' \) -exec cp -n {} "$next/_astro/" \; 2>/dev/null || true
    previous=$(readlink "$SITE/current")
    ln -sfn "$next" "$SITE/current.tmp" && mv -T "$SITE/current.tmp" "$SITE/current"
    [ -n "$previous" ] && [ "$previous" != "$next" ] && rm -rf "$previous"
    last=$sha
    failed_at=0
    echo "[mfsz] rebuilt with the latest entries"
  else
    rm -rf "$next"
    failed_at=$(date +%s)
    failed_sha=$sha
    echo "[mfsz] rebuild failed; still serving the last build, trying again when the entries change or in half an hour"
  fi
done

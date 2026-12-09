# One image that builds and serves: nginx serves the built site, and scripts/serve.sh rebuilds it in place when the
# makers' entries in Fallen change, so the page stays static without a redeploy.
FROM node:24-alpine
RUN apk add --no-cache nginx && rm -f /etc/nginx/http.d/default.conf
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
COPY nginx.conf /etc/nginx/http.d/mfsz.conf
COPY security-headers.conf /etc/nginx/mfsz-security.conf
# The first build, with whatever entries Fallen has now (none if it can't be reached). It also downloads the Chinese
# font into .cache once, for every rebuild after.
RUN (wget -q -T 20 -O /tmp/entries.json https://fallen.hackclub.com/api/faire/entries && node scripts/pull-entries.mjs /tmp/entries.json || true) \
  && npm run build \
  && mkdir -p /srv/site && cp -r dist /srv/site/build-0 && ln -s /srv/site/build-0 /srv/site/current \
  && (sha256sum /tmp/entries.json 2>/dev/null | cut -d' ' -f1 > /srv/site/feed.sha || true)
EXPOSE 80
CMD ["sh", "scripts/serve.sh"]

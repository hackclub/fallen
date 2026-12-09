FROM node:24-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
# The makers' entries, written in Fallen (scripts/pull-entries.mjs). ADD from a URL is fetched on every build and
# only reuses the cached layers below it when the answer is the same, so a rebuild always has the latest entries.
ADD https://fallen.hackclub.com/api/faire/entries /tmp/entries.json
RUN node scripts/pull-entries.mjs /tmp/entries.json && npm run build

FROM nginx:1.29-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist /usr/share/nginx/html
EXPOSE 80

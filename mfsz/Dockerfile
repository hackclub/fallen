FROM node:24-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
# Set to 1 to deploy a preview while the sample projects are still in
ARG ALLOW_SAMPLES=0
RUN ALLOW_SAMPLES=$ALLOW_SAMPLES npm run build

FROM nginx:1.29-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist /usr/share/nginx/html
EXPOSE 80

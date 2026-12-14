FROM alpine:3.24.4 AS build
RUN apk add --no-cache nodejs~24 npm
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts \
 && mkdir -p node_modules

FROM alpine:3.24.4 AS runtime
ARG APP_VERSION=dev
RUN apk add --no-cache nodejs~24 \
 && apk upgrade --no-cache \
 && addgroup -S -g 1001 app \
 && adduser -S -u 1001 -G app -H -h /app -s /sbin/nologin app

WORKDIR /app
ENV NODE_ENV=production \
    PORT=3000 \
    APP_VERSION=${APP_VERSION}

COPY --from=build /app/node_modules ./node_modules
COPY package.json ./
COPY src ./src

USER 1001:1001
EXPOSE 3000
STOPSIGNAL SIGTERM
CMD ["node", "src/server.js"]

# Their repo ships no Dockerfile — the upstream deployment path is Vercel, and
# nothing there runs it elsewhere. This is the smallest addition that puts it
# on the same box as the backend.
#
# Deliberately does not use Next's `output: "standalone"`, which would mean
# editing their next.config. Copying node_modules costs a larger image and
# nothing else on a box that already holds the backend.
#
# node:22 — their package.json pins next 16 / react 19.

FROM node:22-slim AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci

FROM node:22-slim AS build
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .

# NEXT_PUBLIC_* are inlined at build time, not read at runtime, so the backend
# URL has to be present here and not only in docker-compose.
ARG NEXT_PUBLIC_BACKEND_URL
ARG NEXT_PUBLIC_APP_URL
ARG NEXT_PUBLIC_DOCS_URL
ENV NEXT_PUBLIC_BACKEND_URL=$NEXT_PUBLIC_BACKEND_URL \
    NEXT_PUBLIC_APP_URL=$NEXT_PUBLIC_APP_URL \
    NEXT_PUBLIC_DOCS_URL=$NEXT_PUBLIC_DOCS_URL \
    NEXT_TELEMETRY_DISABLED=1

RUN npm run build

FROM node:22-slim AS runtime
WORKDIR /app
ENV NODE_ENV=production NEXT_TELEMETRY_DISABLED=1

COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/.next ./.next
COPY --from=build /app/public ./public
COPY --from=build /app/package.json ./package.json
COPY --from=build /app/next.config.* ./

USER node
EXPOSE 3000
CMD ["npm", "run", "start"]

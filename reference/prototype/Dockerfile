FROM node:22-bookworm-slim AS deps
WORKDIR /app
# Build-Tools nur als Fallback, falls für better-sqlite3 kein Prebuild passt
RUN apt-get update && apt-get install -y --no-install-recommends python3 make g++ && rm -rf /var/lib/apt/lists/*
COPY package.json package-lock.json ./
RUN npm ci --omit=dev

FROM node:22-bookworm-slim
WORKDIR /app
ENV NODE_ENV=production DATA_DIR=/data PORT=3000
COPY --from=deps /app/node_modules ./node_modules
COPY package.json ./
COPY server ./server
COPY public ./public
VOLUME /data
EXPOSE 3000
USER node
CMD ["node", "server/index.ts"]

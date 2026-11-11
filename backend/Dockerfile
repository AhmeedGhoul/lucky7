# FinBardo API — run-only TEST image (see CONTRIBUTING.md). Not a production image:
# dev dependencies stay installed so the ts-node seed scripts can run at start-up.
# Node major matches the maintainer's runtime (Node 26). Debian slim ships OpenSSL for Prisma.
FROM node:26-bookworm-slim AS build
RUN apt-get update \
 && apt-get install -y --no-install-recommends openssl ca-certificates \
 && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY package.json package-lock.json ./
COPY prisma ./prisma
RUN npm ci
COPY . .
RUN npx prisma generate && npm run build

FROM node:26-bookworm-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends openssl ca-certificates \
 && rm -rf /var/lib/apt/lists/*
WORKDIR /app
ENV NODE_ENV=development \
    HOST=0.0.0.0 \
    PORT=3000
COPY --from=build /app /app
RUN chmod +x /app/docker-entrypoint.sh
EXPOSE 3000
ENTRYPOINT ["/app/docker-entrypoint.sh"]

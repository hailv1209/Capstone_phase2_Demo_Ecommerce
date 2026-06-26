FROM node:20-alpine AS builder

WORKDIR /app
RUN corepack enable

COPY package.json pnpm-lock.yaml pnpm-workspace.yaml turbo.json ./
COPY apps/server/package.json apps/server/package.json
COPY apps/web/package.json apps/web/package.json
COPY packages packages
COPY apps/server apps/server

RUN pnpm install --frozen-lockfile
RUN pnpm --filter @react-shop/api prisma:generate
RUN pnpm --filter @react-shop/api build

FROM node:20-alpine AS runner

WORKDIR /app
ENV NODE_ENV=production
ENV PORT=3000

RUN corepack enable
COPY --from=builder /app /app

EXPOSE 3000
CMD ["pnpm", "--filter", "@react-shop/api", "start:prod"]

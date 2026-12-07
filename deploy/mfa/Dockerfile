FROM node:24-bookworm-slim

WORKDIR /app
COPY tools/auth/ tools/auth/
COPY assets/sprites/backgrounds/kora/level_1_1/ruinas_cristalinas.png assets/sprites/backgrounds/kora/level_1_1/
COPY builds/universidad/web-mfa/ builds/universidad/web-mfa/
RUN mkdir /var/lib/kora && chown node:node /var/lib/kora

ENV NODE_ENV=production KORA_AUTH_PORT=8787 KORA_AUTH_DATA_DIR=/var/lib/kora
USER node
EXPOSE 8787
CMD ["node", "tools/auth/server.mjs"]

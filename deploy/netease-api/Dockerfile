FROM node:24-alpine

WORKDIR /app

COPY package.json package-lock.json ./

RUN npm ci --omit=dev \
    && chown -R node:node /app

USER node

EXPOSE 3000

CMD ["node", "-e", "require('./node_modules/NeteaseCloudMusicApi').serveNcmApi({port: 3000})"]

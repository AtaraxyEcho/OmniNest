FROM node:20-alpine

WORKDIR /app

RUN npm init -y \
    && npm install --omit=dev NeteaseCloudMusicApi@4.32.0 \
    && chown -R node:node /app

USER node

EXPOSE 3000

CMD ["node", "-e", "require('./node_modules/NeteaseCloudMusicApi').serveNcmApi({port: 3000})"]

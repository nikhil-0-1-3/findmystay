FROM node:20-slim
ENV NODE_ENV=production
WORKDIR /app
COPY package*.json ./
RUN npm ci --omit=dev
COPY src ./src
# Render injects its own PORT (10000); 8080 is only the local default
ENV PORT=8080
USER node
CMD ["node", "src/server.js"]

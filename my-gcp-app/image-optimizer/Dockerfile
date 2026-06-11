FROM node:18-alpine
WORKDIR /app
RUN apk add --no-cache libc6-compat
COPY package*.json ./
RUN npm ci --only=production
COPY index.js ./
ENV NODE_ENV=production
EXPOSE 8080
CMD ["node", "index.js"]
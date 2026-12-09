# syntax=docker/dockerfile:1.7
# Image de DÉVELOPPEMENT LOCAL : build Angular de production servi par nginx,
# qui relaie /api/web/v1 vers le service `backend` (même origine, cookie de session et CSRF inchangés).
# Utilisé par ../../docker-compose.yml.

ARG NODE_IMAGE=node:26.13.0-slim
ARG NGINX_IMAGE=nginx:stable-alpine

FROM ${NODE_IMAGE} AS build
WORKDIR /app
# package.json impose npm ^11.20.0 avec engine-strict : on aligne la version exacte du projet.
RUN npm install -g npm@11.20.0
COPY package.json package-lock.json .npmrc ./
RUN --mount=type=cache,target=/root/.npm npm ci --no-audit
COPY . .
RUN npm run build

FROM ${NGINX_IMAGE}
COPY docker/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist/worldtech-web/browser/ /usr/share/nginx/html/
EXPOSE 8080

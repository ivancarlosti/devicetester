# syntax=docker/dockerfile:1.7

# Static site: nginx serves the files in public/. The image is built and
# pushed by the shared release pipeline (see .github/workflows/build.yml) to
# ghcr.io/ivancarlosti/devicetester.
FROM nginx:stable-alpine

# Stamped by the release pipeline; the defaults match a plain local build.
ARG VERSION=dev
ARG COMMIT=unknown

LABEL org.opencontainers.image.title="Device Tester" \
      org.opencontainers.image.description="Webcam, microphone and audio output tester" \
      org.opencontainers.image.source="https://github.com/ivancarlosti/devicetester" \
      org.opencontainers.image.version="${VERSION}" \
      org.opencontainers.image.revision="${COMMIT}" \
      org.opencontainers.image.licenses="MIT"

# Reverse proxy defaults. Both are read at container start by
# docker/nginx/40-realip.sh, which writes the realip configuration nginx uses
# to take the client address from X-Forwarded-For. See docker/.env.example.
ENV TRUSTED_PROXY_HOPS=0 \
    TRUSTED_PROXIES=

# Server and cache policy, plus the runtime hook that renders the trusted
# proxy configuration before nginx starts.
COPY docker/nginx/default.conf /etc/nginx/conf.d/default.conf
COPY docker/nginx/40-realip.sh /docker-entrypoint.d/40-realip.sh
RUN chmod 0755 /docker-entrypoint.d/40-realip.sh \
 && nginx -t

COPY public/ /usr/share/nginx/html/

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD ["wget", "-q", "-O", "/dev/null", "http://127.0.0.1/"]

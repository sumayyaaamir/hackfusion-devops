FROM nginxinc/nginx-unprivileged:stable-alpine-slim

# Security fixes released after the base image was built.
USER root
RUN apk upgrade --no-cache \
 && apk add --no-cache -X "https://nginx.org/packages/alpine/v$(cut -d. -f1,2 /etc/alpine-release)/main" "nginx>=1.30.9" \
 && chown -R 101:0 /etc/nginx/conf.d /var/cache/nginx
USER 101

COPY --chmod=755 templates/default.conf.template /etc/nginx/templates/default.conf.template
COPY --chmod=755 public/ /usr/share/nginx/html/

# Where the application tier lives. Kubernetes overrides this.
ENV BACKEND_HOST=backend:5000 NGINX_ENTRYPOINT_LOCAL_RESOLVERS=1

EXPOSE 8080
HEALTHCHECK --interval=10s --timeout=3s --retries=5 \
  CMD ["wget", "-q", "-O", "/dev/null", "http://127.0.0.1:8080/healthz"]

FROM postgres:17-alpine

# Security fixes released after the base image was built. gosu is only needed
# to switch away from root, and this image never starts as root.
RUN apk upgrade --no-cache && rm /usr/local/bin/gosu

COPY --chmod=644 init.sql /docker-entrypoint-initdb.d/init.sql
USER postgres

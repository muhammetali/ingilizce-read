# The proxy of the live server, with its rules, the site and the files of the panel. Built with infra/caddy/ as its context.
FROM caddy:2-alpine
COPY Caddyfile /etc/caddy/Caddyfile
COPY --from=web /app/static /srv/static
COPY --from=site . /srv/site
# It listens above port 1024, so it needs no right of its own; with one it would not start without all privileges.
RUN setcap -r /usr/bin/caddy
# It keeps nothing, but looks for a place where it could.
ENV XDG_DATA_HOME=/tmp XDG_CONFIG_HOME=/tmp
USER 10001:10001

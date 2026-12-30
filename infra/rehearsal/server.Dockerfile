# A server like the live one for `make rehearsal`: it has a Docker and an nginx of its own, and a neighbour whose site
# must not notice anything. Only for tests; it runs with all privileges, because a Docker inside of a Docker needs them.
FROM ubuntu:24.04
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl docker.io docker-compose-v2 iproute2 nginx openssh-server openssl systemd \
    && rm -rf /var/lib/apt/lists/* /etc/nginx/sites-enabled/default
RUN useradd --create-home --shell /bin/bash --groups docker deployer \
    && install -d -m 700 -o deployer -g deployer ~deployer/.ssh \
    && install -d /run/sshd \
    && openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj /CN=example \
      -keyout /etc/ssl/private/rehearsal.key -out /etc/ssl/certs/rehearsal.pem 2>/dev/null
COPY neighbour.conf /etc/nginx/sites-enabled/neighbour.conf
COPY security.conf /etc/nginx/conf.d/security.conf
COPY start.sh /start.sh
VOLUME /var/lib/docker
CMD ["/start.sh"]

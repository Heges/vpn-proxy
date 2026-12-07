FROM ghcr.io/wiresock/alighieri:0.8.0@sha256:13e45323c1f08d06adb7ec9e017ca76800f82e0458b784cf95ed7a7d26a9ee1b AS socks_distribution

FROM tailscale/tailscale:v1.104.7 AS base

RUN apk add --no-cache bash curl iproute2 tinyproxy
COPY tinyproxy.conf /etc/tinyproxy/shy2.conf
COPY start.sh /usr/local/bin/start-shy2-proxy
RUN sed -i 's/\r$//' /usr/local/bin/start-shy2-proxy /etc/tinyproxy/shy2.conf \
    && chmod 755 /usr/local/bin/start-shy2-proxy

ENTRYPOINT ["/usr/local/bin/start-shy2-proxy"]

FROM base AS discord
# Alighieri is linked to glibc. Run the vendor build with its own libraries as an unprivileged user.
RUN apk add --no-cache coreutils
COPY --from=socks_distribution / /opt/alighieri/
COPY alighieri.conf /opt/alighieri/etc/alighieri/alighieri.conf
COPY start-discord-proxy.sh /usr/local/bin/start-discord-proxy
RUN sed -i 's/\r$//' /usr/local/bin/start-discord-proxy /opt/alighieri/etc/alighieri/alighieri.conf \
    && chmod 755 /usr/local/bin/start-discord-proxy \
    && printf 'nameserver 1.1.1.1\nnameserver 1.0.0.1\n' > /opt/alighieri/etc/resolv.conf \
    && chroot --userspec=65532:65532 /opt/alighieri /usr/local/bin/alighieri --check --config /etc/alighieri/alighieri.conf

FROM base AS http

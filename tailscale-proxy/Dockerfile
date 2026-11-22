FROM tailscale/tailscale:v1.104.7

RUN apk add --no-cache bash curl iproute2 tinyproxy
COPY tinyproxy.conf /etc/tinyproxy/shy2.conf
COPY start.sh /usr/local/bin/start-shy2-proxy
RUN sed -i 's/\r$//' /usr/local/bin/start-shy2-proxy /etc/tinyproxy/shy2.conf \
    && chmod 755 /usr/local/bin/start-shy2-proxy

ENTRYPOINT ["/usr/local/bin/start-shy2-proxy"]

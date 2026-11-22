#!/bin/bash
set -euo pipefail

proxy_uid=$(id -u tinyproxy)

# Only replies to the proxy's incoming clients may leave on the Docker network.
# New outbound TCP connections, including HTTPS CONNECT, must use tailscale0.
for firewall in iptables ip6tables; do
    guard=(-p tcp ! -o tailscale0 -m owner --uid-owner "$proxy_uid" -m conntrack --ctdir ORIGINAL -j REJECT)
    "$firewall" -w -C OUTPUT "${guard[@]}" 2>/dev/null || "$firewall" -w -I OUTPUT 1 "${guard[@]}"
done

# Block peers before tailscaled's INPUT rules. Docker publishes only on host loopback.
peer_guard=(-i tailscale0 -p tcp --dport 18721 -j DROP)
iptables -w -t mangle -C PREROUTING "${peer_guard[@]}" 2>/dev/null ||
    iptables -w -t mangle -I PREROUTING 1 "${peer_guard[@]}"

# Return traffic on published connections must reach their Docker gateway.
if ! ip -4 rule show pref 5100 | grep -q 'sport 18721 lookup main'; then
    ip -4 rule add pref 5100 ipproto tcp sport 18721 lookup main
fi

/usr/local/bin/containerboot &
tailscale_pid=$!
tinyproxy -d -c /etc/tinyproxy/shy2.conf &
proxy_pid=$!

stop_children() {
    kill -TERM "$tailscale_pid" "$proxy_pid" 2>/dev/null || true
    wait "$tailscale_pid" "$proxy_pid" 2>/dev/null || true
}
trap stop_children EXIT
trap 'exit 0' TERM INT
wait -n "$tailscale_pid" "$proxy_pid"

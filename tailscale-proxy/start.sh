#!/bin/bash
set -euo pipefail

proxy_uid=$(id -u tinyproxy)

proxy_tcp=(-p tcp ! -o tailscale0 -m owner --uid-owner "$proxy_uid")

# IPv4 replies to Windows clients must be able to return through Docker.
ipv4_guard=("${proxy_tcp[@]}" -m conntrack --ctdir ORIGINAL -j REJECT)
iptables -w -C OUTPUT "${ipv4_guard[@]}" 2>/dev/null ||
    iptables -w -I OUTPUT 1 "${ipv4_guard[@]}"

if [[ ${PROXY_IPV4_ONLY:-false} == true ]]; then
    # Docker sets both current interfaces and the default for future ones (including tailscale0).
    for setting in /proc/sys/net/ipv6/conf/*/disable_ipv6; do
        if [[ ! -r "$setting" || $(<"$setting") != 1 ]]; then
            echo "IPv4-only mode requires $setting to be 1. Check the Compose sysctls." >&2
            exit 1
        fi
    done
    echo "IPv4-only mode: IPv6 is disabled in the proxy container."
else
    # Tinyproxy listens on IPv4 only, so every IPv6 TCP connection it opens must use tailscale0.
    ipv6_guard=("${proxy_tcp[@]}" -j DROP)
    ip6tables -w -C OUTPUT "${ipv6_guard[@]}" 2>/dev/null ||
        ip6tables -w -I OUTPUT 1 "${ipv6_guard[@]}"
fi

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

children=("$tailscale_pid" "$proxy_pid")
if [[ -x /usr/local/bin/start-discord-proxy ]]; then
    /usr/local/bin/start-discord-proxy &
    children+=("$!")
fi

stop_children() {
    kill -TERM "${children[@]}" 2>/dev/null || true
    wait "${children[@]}" 2>/dev/null || true
}
trap stop_children EXIT
trap 'exit 0' TERM INT
wait -n "${children[@]}"

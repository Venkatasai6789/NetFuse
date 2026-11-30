#!/bin/sh
# Container entrypoint for NetFuse bondd: configures container NAT/MASQUERADE + DNS forwarding to unbound,
# then hands off to /usr/local/bin/netfuse-bondd.
set -eu

TUN_SUBNET="${TUN_SUBNET:-10.8.0.0/16}"
WAN_IF="${WAN_IF:-$(ip route 2>/dev/null | awk '/default/ {print $5; exit}')}"
if [ -z "${WAN_IF}" ]; then
  WAN_IF="eth0"
fi

UNBOUND_IP="${DNS_UPSTREAM_IP:-}"
if [ -z "${UNBOUND_IP}" ]; then
  for _ in 1 2 3 4 5; do
    UNBOUND_IP="$(getent hosts unbound 2>/dev/null | awk '{print $1; exit}' || true)"
    if [ -n "${UNBOUND_IP}" ]; then
      break
    fi
    sleep 0.5
  done
fi

echo "[netfuse-bondd] Configuring nftables on WAN_IF=${WAN_IF}, TUN_SUBNET=${TUN_SUBNET}, UNBOUND_IP=${UNBOUND_IP:-none}"
nft delete table inet netfuse_filter 2>/dev/null || true
nft delete table ip netfuse_nat 2>/dev/null || true

if [ -n "${UNBOUND_IP}" ]; then
  nft -f - <<EOF
table inet netfuse_filter {
  chain forward {
    type filter hook forward priority 0; policy accept;
    ct state established,related accept
    ip saddr ${TUN_SUBNET} ip daddr ${UNBOUND_IP} udp dport 53 accept
    ip saddr ${TUN_SUBNET} ip daddr ${UNBOUND_IP} tcp dport 53 accept
    ip saddr ${TUN_SUBNET} ip daddr 10.0.0.0/8 drop
    ip saddr ${TUN_SUBNET} ip daddr 172.16.0.0/12 drop
    ip saddr ${TUN_SUBNET} ip daddr 192.168.0.0/16 drop
    ip saddr ${TUN_SUBNET} ip daddr 169.254.0.0/16 drop
    ip saddr ${TUN_SUBNET} tcp dport 25 drop
  }
}
table ip netfuse_nat {
  chain prerouting {
    type nat hook prerouting priority -100; policy accept;
    ip saddr ${TUN_SUBNET} ip daddr 10.8.0.1 udp dport 53 dnat to ${UNBOUND_IP}:53
    ip saddr ${TUN_SUBNET} ip daddr 10.8.0.1 tcp dport 53 dnat to ${UNBOUND_IP}:53
  }
  chain postrouting {
    type nat hook postrouting priority 100; policy accept;
    ip saddr ${TUN_SUBNET} oifname "${WAN_IF}" masquerade
  }
}
EOF
else
  nft -f - <<EOF
table inet netfuse_filter {
  chain forward {
    type filter hook forward priority 0; policy accept;
    ct state established,related accept
    ip saddr ${TUN_SUBNET} ip daddr 10.0.0.0/8 drop
    ip saddr ${TUN_SUBNET} ip daddr 172.16.0.0/12 drop
    ip saddr ${TUN_SUBNET} ip daddr 192.168.0.0/16 drop
    ip saddr ${TUN_SUBNET} ip daddr 169.254.0.0/16 drop
    ip saddr ${TUN_SUBNET} tcp dport 25 drop
  }
}
table ip netfuse_nat {
  chain postrouting {
    type nat hook postrouting priority 100; policy accept;
    ip saddr ${TUN_SUBNET} oifname "${WAN_IF}" masquerade
  }
}
EOF
fi

exec /usr/local/bin/netfuse-bondd "$@"

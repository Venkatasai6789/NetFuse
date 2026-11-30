#!/usr/bin/env bash
# NetFuse bondd Linux VPS host setup (ARCH §8.4, Prompt 18).
# Enables IPv4 forwarding, configures NAT MASQUERADE for tunnel subnet 10.8.0.0/16,
# and blocks egress to private RFC1918 networks, cloud metadata (169.254.0.0/16), and outbound SMTP (TCP 25).
set -euo pipefail

TUN_SUBNET="${TUN_SUBNET:-10.8.0.0/16}"
WAN_IF="${WAN_IF:-$(ip route 2>/dev/null | awk '/default/ {print $5; exit}')}"
WAN_IF="${WAN_IF:-eth0}"
DNS_UPSTREAM_IP="${DNS_UPSTREAM_IP:-}"

echo "[netfuse] Enabling IPv4 forwarding..."
sysctl -w net.ipv4.ip_forward=1

if command -v nft >/dev/null 2>&1; then
  echo "[netfuse] Applying nftables NAT and egress isolation rules on ${WAN_IF}..."
  nft delete table inet netfuse_filter 2>/dev/null || true
  nft delete table ip netfuse_nat 2>/dev/null || true
  DNS_FILTER_RULES=""
  DNS_NAT_RULES=""
  if [ -n "${DNS_UPSTREAM_IP}" ]; then
    DNS_FILTER_RULES="
    ip saddr ${TUN_SUBNET} ip daddr ${DNS_UPSTREAM_IP} udp dport 53 accept
    ip saddr ${TUN_SUBNET} ip daddr ${DNS_UPSTREAM_IP} tcp dport 53 accept"
    DNS_NAT_RULES="
  chain prerouting {
    type nat hook prerouting priority -100; policy accept;
    ip saddr ${TUN_SUBNET} ip daddr 10.8.0.1 udp dport 53 dnat to ${DNS_UPSTREAM_IP}:53
    ip saddr ${TUN_SUBNET} ip daddr 10.8.0.1 tcp dport 53 dnat to ${DNS_UPSTREAM_IP}:53
  }"
  fi
  nft -f - <<EOF
table inet netfuse_filter {
  chain forward {
    type filter hook forward priority 0; policy accept;
    ct state established,related accept${DNS_FILTER_RULES}
    ip saddr ${TUN_SUBNET} ip daddr 10.0.0.0/8 drop
    ip saddr ${TUN_SUBNET} ip daddr 172.16.0.0/12 drop
    ip saddr ${TUN_SUBNET} ip daddr 192.168.0.0/16 drop
    ip saddr ${TUN_SUBNET} ip daddr 169.254.0.0/16 drop
    ip saddr ${TUN_SUBNET} tcp dport 25 drop
  }
}
table ip netfuse_nat {${DNS_NAT_RULES}
  chain postrouting {
    type nat hook postrouting priority 100; policy accept;
    ip saddr ${TUN_SUBNET} oifname "${WAN_IF}" masquerade
  }
}
EOF
else
  echo "[netfuse] nft not found; falling back to iptables..."
  iptables -t nat -C POSTROUTING -s "${TUN_SUBNET}" -o "${WAN_IF}" -j MASQUERADE 2>/dev/null || \
    iptables -t nat -A POSTROUTING -s "${TUN_SUBNET}" -o "${WAN_IF}" -j MASQUERADE
  for cidr in 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16 169.254.0.0/16; do
    iptables -C FORWARD -s "${TUN_SUBNET}" -d "${cidr}" -j DROP 2>/dev/null || \
      iptables -A FORWARD -s "${TUN_SUBNET}" -d "${cidr}" -j DROP
  done
  iptables -C FORWARD -s "${TUN_SUBNET}" -p tcp --dport 25 -j DROP 2>/dev/null || \
    iptables -A FORWARD -s "${TUN_SUBNET}" -p tcp --dport 25 -j DROP
fi

echo "[netfuse] Host networking configured for ${TUN_SUBNET} -> ${WAN_IF}."

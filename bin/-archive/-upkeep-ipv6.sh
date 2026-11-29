#!/bin/sh

set -euo pipefail

ROUTER_HOST="hjs0aj87e30.sn.mynetname.net"
HE_USER="empjustine"
HE_UPDATE_KEY="${HE_UPDATE_KEY:?set HE_UPDATE_KEY in the environment}"
HE_TUNNEL_ID="1034671"
STATE_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/he-tunnel-ip"

mkdir -p "$(dirname "$STATE_FILE")"

NEW_IP="$(curl -fsS --max-time 10 https://ipinfo.io/ip | tr -d '[:space:]')"

if [[ ! "$NEW_IP" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]]; then
    echo "ERROR: bogus upstream IPv4: '$NEW_IP'" >&2
    exit 1
fi

OLD_IP=""
[[ -f "$STATE_FILE" ]] && OLD_IP="$(cat "$STATE_FILE")"

if [[ "$NEW_IP" == "$OLD_IP" ]]; then
    echo "IP unchanged ($NEW_IP), nothing to do."
    exit 0
fi

echo "IP changed: '$OLD_IP' -> '$NEW_IP'"

HE_RESPONSE="$(curl -fsS --max-time 15 \
  "https://ipv4.tunnelbroker.net/nic/update?username=${HE_USER}&password=${HE_UPDATE_KEY}&hostname=${HE_TUNNEL_ID}")"
echo "HE response: $HE_RESPONSE"

case "$HE_RESPONSE" in
  good*|nochg*) ;;
  *)
    echo "ERROR: unexpected HE response, aborting router update" >&2
    exit 1
    ;;
esac

ssh "$ROUTER_HOST" "/interface 6to4 set [find name=he-tunnel] local-address=${NEW_IP}"

echo "$NEW_IP" > "$STATE_FILE"
echo "Update complete."
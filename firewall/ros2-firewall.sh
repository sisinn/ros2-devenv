#!/usr/bin/env bash
# Turn the rules in ros2-firewall.nft on for a development session and off
# again. Nothing is installed: a reboot turns them off as well.
# Usage: ros2-firewall.sh on|off|status
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
as_root() { if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo "$@"; fi; }
is_on() { as_root nft list table inet ros2_guard >/dev/null 2>&1; }

# Restricted networks that containers are using right now
in_use() {
  local bridge
  for bridge in /sys/class/net/ros2-*; do
    if [ -n "$(ls -A "$bridge/brif" 2>/dev/null)" ]; then basename "$bridge"; fi
  done
}

case "${1:-}" in
  on)
    as_root nft -f "$here/ros2-firewall.nft"
    echo "on"
    ;;
  off)
    used="$(in_use)"
    if [ -n "$used" ]; then
      echo "containers are still running in: ${used//$'\n'/, }" >&2
      echo "run \"docker compose down\" there first" >&2
      exit 1
    fi
    if is_on; then as_root nft delete table inet ros2_guard; fi
    echo "off"
    ;;
  status)
    if is_on; then echo "on"; else echo "off"; exit 1; fi
    ;;
  *)
    echo "usage: $(basename "$0") on|off|status" >&2
    exit 2
    ;;
esac

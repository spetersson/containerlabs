#!/bin/sh
# Start all SCION services for one AS.
# The control service, daemon and dispatcher run in the background, and the router runs
# in the foreground, so the container stops when the router stops.
set -e

scion-control --config /etc/scion/cs.toml &
scion-daemon --config /etc/scion/sd.toml &
scion-dispatcher --config /etc/scion/dispatcher.toml &

# The router connects to the far end of each link when it starts, so wait
# until the underlay IPs in topology.json are configured on this node
# (containerlab adds them with exec after the links are attached).
for ip in $(grep -o '"local": *"[^"]*"' /etc/scion/topology.json | sed 's/.*"\(.*\):[0-9]*"/\1/'); do
  until ip -o addr show | grep -q " inet $ip/"; do
    sleep 1
  done
done

exec scion-router --config /etc/scion/br.toml

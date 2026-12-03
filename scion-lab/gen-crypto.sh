#!/usr/bin/env bash
# Generate the TRC, AS certificates and master keys for the lab, and copy them
# into config/asN/ (certs/, crypto/, keys/).
#
# Usage: ./gen-crypto.sh [validity]     default validity: 365d
set -euo pipefail

SCION_IMAGE="${SCION_IMAGE:-scion:0.15.2}"
VALIDITY="${1:-365d}"

cd "$(dirname "$0")"
rm -rf gen

docker run --rm \
  --user "$(id -u):$(id -g)" \
  -v "$PWD:/work" -w /work \
  --entrypoint scion-pki \
  "$SCION_IMAGE" \
  testcrypto -t scion-lab.topo -o gen --as-validity "$VALIDITY"

for n in 1 2 3 4; do
  as="config/as${n}"
  rm -rf "$as/certs" "$as/crypto" "$as/keys"
  mkdir -p "$as/certs" "$as/keys"
  cp gen/trcs/*.trc "$as/certs/"
  cp -r "gen/ASff00_0_${n}/crypto" "$as/crypto"
  head -c 16 /dev/urandom | base64 > "$as/keys/master0.key"
  head -c 16 /dev/urandom | base64 > "$as/keys/master1.key"
done

rm -rf gen
echo "Crypto written to config/as1..as4"

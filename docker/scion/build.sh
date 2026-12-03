#!/usr/bin/env bash
# Build the SCION images from a SCION release tar.gz.
#
# Usage: ./build.sh [version] [arch]
#   ./build.sh                 # 0.15.2, amd64
#   ./build.sh 0.15.2 arm64
#
# The release used is:
#   https://github.com/scionproto/scion/releases/download/v<version>/scion_<version>_deb_<arch>.tar.gz
set -euo pipefail

SCION_VERSION="${1:-0.15.2}"
SCION_ARCH="${2:-amd64}"
COMPONENTS=(control daemon dispatcher ip-gateway router)

cd "$(dirname "$0")"

echo "Using scion_${SCION_VERSION}_deb_${SCION_ARCH}.tar.gz"

for c in "${COMPONENTS[@]}"; do
  echo "==> Building scion-${c}:${SCION_VERSION}"
  docker build \
    --build-arg SCION_VERSION="${SCION_VERSION}" \
    --build-arg SCION_ARCH="${SCION_ARCH}" \
    -f "Dockerfile.${c}" \
    -t "scion-${c}:${SCION_VERSION}" \
    .
done

echo "==> Building scion:${SCION_VERSION} (all services for one AS)"
docker build \
  --build-arg SCION_VERSION="${SCION_VERSION}" \
  --build-arg SCION_ARCH="${SCION_ARCH}" \
  -f Dockerfile.scion \
  -t "scion:${SCION_VERSION}" \
  .

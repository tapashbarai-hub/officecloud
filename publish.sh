#!/usr/bin/env bash
set -euo pipefail

# Build and push both custom images (owncloud-onlyoffice and owncloud-onlyoffice-proxy)
# to Docker Hub or GitHub Container Registry (ghcr.io).
#
# Usage:
#   ./publish.sh <registry-namespace> [tag] [platforms]
# Examples:
#   ./publish.sh mydockerhubuser 10.16
#   ./publish.sh ghcr.io/mygithubuser 10.16 linux/amd64,linux/arm64

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <registry-namespace> [tag] [platforms]" >&2
  echo "Example (Docker Hub): $0 mydockerhubuser 10.16" >&2
  echo "Example (GHCR):       $0 ghcr.io/mygithubuser 10.16" >&2
  exit 1
fi

NAMESPACE="${1%/}"
TAG="${2:-10.16}"
PLATFORMS="${3:-linux/amd64,linux/arm64}"
OWNCLOUD_VERSION="${OWNCLOUD_VERSION:-10.16}"
ONLYOFFICE_APP_VERSION="${ONLYOFFICE_APP_VERSION:-v10.0.0}"

APP_IMAGE="${NAMESPACE}/owncloud-onlyoffice:${TAG}"
APP_LATEST="${NAMESPACE}/owncloud-onlyoffice:latest"
PROXY_IMAGE="${NAMESPACE}/owncloud-onlyoffice-proxy:${TAG}"
PROXY_LATEST="${NAMESPACE}/owncloud-onlyoffice-proxy:latest"

echo "Publishing multi-arch images (${PLATFORMS}):"
echo "  - ${APP_IMAGE} (+ latest)"
echo "  - ${PROXY_IMAGE} (+ latest)"

if ! docker buildx inspect owncloud-builder >/dev/null 2>&1; then
  docker buildx create --name owncloud-builder --use
else
  docker buildx use owncloud-builder
fi

docker buildx build \
  --platform "${PLATFORMS}" \
  --build-arg "OWNCLOUD_VERSION=${OWNCLOUD_VERSION}" \
  --build-arg "ONLYOFFICE_APP_VERSION=${ONLYOFFICE_APP_VERSION}" \
  -t "${APP_IMAGE}" \
  -t "${APP_LATEST}" \
  --push \
  ./owncloud

docker buildx build \
  --platform "${PLATFORMS}" \
  -t "${PROXY_IMAGE}" \
  -t "${PROXY_LATEST}" \
  --push \
  ./nginx

echo ""
echo "Done! To deploy on any Docker host, set in .env:"
echo "  OWNCLOUD_IMAGE=${APP_IMAGE}"
echo "  PROXY_IMAGE=${PROXY_IMAGE}"
echo "Then run: docker compose -f docker-compose.prod.yml pull && docker compose -f docker-compose.prod.yml up -d"

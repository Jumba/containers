#!/usr/bin/env bash
set -euo pipefail

# Uploads artifacts from containers/downloads/stacksmith to a GitHub Release
# Usage:
#   TAG=vYYYYMMDD-1 ./containers/scripts/upload_stacksmith_artifacts.sh
#   ./containers/scripts/upload_stacksmith_artifacts.sh vYYYYMMDD-1

TAG=${TAG:-${1:-}}

if [[ -z "${TAG}" ]]; then
  echo "ERROR: TAG is required (env TAG or first arg)" >&2
  exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DOWNLOADS_DIR="${ROOT_DIR}/downloads/stacksmith"

if ! command -v gh >/dev/null 2>&1; then
  echo "ERROR: gh CLI not found. Install GitHub CLI first." >&2
  exit 1
fi

# Verify we are in a Git repo and gh is authenticated
if ! gh repo view >/dev/null 2>&1; then
  echo "ERROR: Not in a Git repo or gh not authenticated." >&2
  exit 1
fi

if [[ ! -d "${DOWNLOADS_DIR}" ]]; then
  echo "ERROR: downloads directory not found: ${DOWNLOADS_DIR}" >&2
  exit 1
fi

echo "Ensuring release ${TAG} exists..."
if ! gh release view "${TAG}" >/dev/null 2>&1; then
  gh release create "${TAG}" \
    --title "Stacksmith cache (${TAG})" \
    --notes "Mirrored Bitnami stacksmith artifacts for local builds." >/dev/null
fi

echo "Collecting artifacts under ${DOWNLOADS_DIR}..."
# Deduplicate by basename to avoid uploading duplicates across folders
mapfile -t FILES < <(find "${DOWNLOADS_DIR}" -type f \( -name "*.tar.gz" -o -name "*.sha256" \) \
  | awk -F/ '!seen[$NF]++ {print $0}')

if [[ ${#FILES[@]} -eq 0 ]]; then
  echo "No artifacts found to upload." >&2
  exit 1
fi

echo "Uploading ${#FILES[@]} artifacts to release ${TAG}..."
# Upload in chunks to keep gh invocation manageable
chunk_size=50
for ((i=0; i<${#FILES[@]}; i+=chunk_size)); do
  chunk=("${FILES[@]:i:chunk_size}")
  echo " - $(printf "%s\n" "${chunk[@]}" | wc -l | xargs) files"
  gh release upload "${TAG}" --clobber "${chunk[@]}"
done

echo "Done. Release assets are available at:"
echo "  https://github.com/$(gh repo view --json nameWithOwner -q .nameWithOwner)/releases/tag/${TAG}"


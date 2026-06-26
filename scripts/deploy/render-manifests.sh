#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
RENDER_DIR="${RENDER_DIR:-${ROOT_DIR}/.tmp/deploy/rendered-manifests}"

: "${AWS_REGION:?Set AWS_REGION}"
: "${AWS_ACCOUNT_ID:?Set AWS_ACCOUNT_ID}"
: "${IMAGE_TAG:?Set IMAGE_TAG}"

API_IMAGE="${ECOMMERCE_API_IMAGE:-${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/tf3-cdo02/ecommerce-api:${IMAGE_TAG}}"
WEB_IMAGE="${ECOMMERCE_WEB_IMAGE:-${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/tf3-cdo02/ecommerce-web:${IMAGE_TAG}}"

rm -rf "${RENDER_DIR}"
mkdir -p "${RENDER_DIR}"

for subdir in apps jobs monitoring; do
  mkdir -p "${RENDER_DIR}/${subdir}"
  cp "${ROOT_DIR}/manifests/${subdir}/"* "${RENDER_DIR}/${subdir}/"
done

replace_in_file() {
  local file="$1"
  local text
  text="$(<"${file}")"
  text="${text//AWS_ACCOUNT_ID.dkr.ecr.AWS_REGION.amazonaws.com\/tf3-cdo02\/ecommerce-api:latest/${API_IMAGE}}"
  text="${text//AWS_ACCOUNT_ID.dkr.ecr.AWS_REGION.amazonaws.com\/tf3-cdo02\/ecommerce-web:latest/${WEB_IMAGE}}"
  text="${text//CHANGE_ME_ECOMMERCE_API_IMAGE/${API_IMAGE}}"
  text="${text//CHANGE_ME_ECOMMERCE_WEB_IMAGE/${WEB_IMAGE}}"
  text="${text//YOUR_ECR_URL\/tf3-cdo02\/ecommerce-api:latest/${API_IMAGE}}"
  text="${text//YOUR_ECR_URL\/tf3-cdo02\/ecommerce-web:latest/${WEB_IMAGE}}"
  printf '%s\n' "${text}" > "${file}"
}

while IFS= read -r -d '' file; do
  replace_in_file "$file"
done < <(find "${RENDER_DIR}" -type f \( -name '*.yaml' -o -name '*.yml' \) -print0)

echo "Rendered manifests to ${RENDER_DIR}"
echo "Backend image: ${API_IMAGE}"
echo "Frontend image: ${WEB_IMAGE}"

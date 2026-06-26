#!/usr/bin/env bash
set -euo pipefail

: "${AWS_REGION:?Set AWS_REGION}"
: "${AWS_ACCOUNT_ID:?Set AWS_ACCOUNT_ID}"

IMAGE_TAG="${IMAGE_TAG:-latest}"
API_REPO="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/tf3-cdo02/ecommerce-api"
WEB_REPO="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/tf3-cdo02/ecommerce-web"
DOCKER_BUILD_RETRIES="${DOCKER_BUILD_RETRIES:-3}"
DOCKER_BUILD_TIMEOUT_SECONDS="${DOCKER_BUILD_TIMEOUT_SECONDS:-1800}"
DOCKER_PUSH_TIMEOUT_SECONDS="${DOCKER_PUSH_TIMEOUT_SECONDS:-300}"
BUILDKIT_PROGRESS="${BUILDKIT_PROGRESS:-plain}"

if ! docker info >/dev/null 2>&1; then
  echo "Docker daemon is not running. Start Docker Desktop and retry." >&2
  exit 1
fi

retry() {
  local label="$1"
  shift
  local attempt=1

  until "$@"; do
    local status=$?
    if [[ "${attempt}" -ge "${DOCKER_BUILD_RETRIES}" ]]; then
      echo "${label} failed after ${attempt} attempt(s)." >&2
      return "${status}"
    fi

    echo "${label} failed with exit code ${status}; retrying in $((attempt * 10))s (${attempt}/${DOCKER_BUILD_RETRIES})..." >&2
    sleep $((attempt * 10))
    attempt=$((attempt + 1))
  done
}

run_with_timeout() {
  local seconds="$1"
  shift

  if command -v timeout >/dev/null 2>&1; then
    timeout "${seconds}" "$@"
  else
    "$@"
  fi
}

aws ecr get-login-password --region "${AWS_REGION}" \
  | docker login --username AWS --password-stdin "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"

retry "Backend docker build" run_with_timeout "${DOCKER_BUILD_TIMEOUT_SECONDS}" docker build \
  --progress="${BUILDKIT_PROGRESS}" \
  -f apps/server/Dockerfile \
  -t "${API_REPO}:${IMAGE_TAG}" .
retry "Backend docker push" run_with_timeout "${DOCKER_PUSH_TIMEOUT_SECONDS}" docker push "${API_REPO}:${IMAGE_TAG}"

retry "Frontend docker build" run_with_timeout "${DOCKER_BUILD_TIMEOUT_SECONDS}" docker build \
  --progress="${BUILDKIT_PROGRESS}" \
  -f apps/web/Dockerfile \
  --build-arg NEXT_PUBLIC_API_URL="${NEXT_PUBLIC_API_URL:-http://localhost:5001}" \
  -t "${WEB_REPO}:${IMAGE_TAG}" .
retry "Frontend docker push" run_with_timeout "${DOCKER_PUSH_TIMEOUT_SECONDS}" docker push "${WEB_REPO}:${IMAGE_TAG}"

echo "Pushed:"
echo "  ${API_REPO}:${IMAGE_TAG}"
echo "  ${WEB_REPO}:${IMAGE_TAG}"

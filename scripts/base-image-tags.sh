#!/usr/bin/env bash
# Emit Docker image tags for a Python base image (local name + registry).
# Usage:
#   eval "$(./scripts/base-image-tags.sh keepsake-fastapi base-images/fastapi 3.12)"
set -euo pipefail

IMAGE_NAME="${1:?image name required}"
CONTEXT_DIR="${2:?context dir required}"
_RAW_PY="${3:-3.12}"

# Normalize: 3.12 | 312 | py312 → py312
_norm="${_RAW_PY#py}"
_norm="${_norm//./}"
if [[ ! "${_norm}" =~ ^[0-9]{2,3}$ ]]; then
  echo "Invalid PYTHON_VERSION: ${_RAW_PY} (use 3.12, 312, or py312)" >&2
  exit 1
fi
PY_TAG="py${_norm}"

LOCAL_REGISTRY="${LOCAL_REGISTRY:-localhost:30500}"

DEPS_HASH="$(
  cat "${CONTEXT_DIR}/pyproject.toml" "${CONTEXT_DIR}/Dockerfile.base" \
    | sha256sum \
    | cut -c1-12
)"
VERSIONED_TAG="${PY_TAG}-deps-${DEPS_HASH}"

echo "export BASE_PY_TAG=${PY_TAG}"
echo "export BASE_DEPS_HASH=${DEPS_HASH}"
echo "export BASE_VERSIONED_TAG=${VERSIONED_TAG}"
echo "export BASE_IMAGE_LOCAL=${IMAGE_NAME}:${VERSIONED_TAG}"
echo "export BASE_IMAGE_REGISTRY=${LOCAL_REGISTRY}/${IMAGE_NAME}:${VERSIONED_TAG}"

TAGS=""
for t in "${PY_TAG}" "deps-${DEPS_HASH}" "${VERSIONED_TAG}"; do
  TAGS="${TAGS} -t ${IMAGE_NAME}:${t} -t ${LOCAL_REGISTRY}/${IMAGE_NAME}:${t}"
done
# latest alias only for the current default Python line (3.12)
if [[ "${PY_TAG}" == "py312" ]]; then
  TAGS="${TAGS} -t ${IMAGE_NAME}:latest -t ${LOCAL_REGISTRY}/${IMAGE_NAME}:latest"
fi
echo "export BASE_DOCKER_TAGS=\"${TAGS}\""

PUSH_TAGS="${PY_TAG} deps-${DEPS_HASH} ${VERSIONED_TAG}"
if [[ "${PY_TAG}" == "py312" ]]; then
  PUSH_TAGS="${PUSH_TAGS} latest"
fi
echo "export BASE_PUSH_TAGS=\"${PUSH_TAGS}\""

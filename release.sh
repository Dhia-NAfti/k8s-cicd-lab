#!/usr/bin/env bash
set -Eeuo pipefail

NAMESPACE="container-lab"
DEPLOYMENT="cicd-web"
CONTAINER="web"
URL="http://cicd.local"
KUBECTL=(sudo k3s kubectl)

if [[ $# -ne 1 ]]; then
    echo "Usage: $0 <version>"
    exit 1
fi

VERSION="$1"

if [[ ! "$VERSION" =~ ^[a-zA-Z0-9._-]+$ ]]; then
    echo "ERROR: Invalid version."
    exit 1
fi

IMAGE="docker.io/library/k8s-cicd-app:${VERSION}"

# Check image availability.
if ! sudo k3s ctr images list -q | grep -Fxq "$IMAGE"; then
    echo "ERROR: Image $IMAGE is unavailable."
    exit 1
fi

# Capture currently deployed image.
PREVIOUS_IMAGE=$("${KUBECTL[@]}" get deployment "$DEPLOYMENT" \
    -n "$NAMESPACE" \
    -o jsonpath='{.spec.template.spec.containers[?(@.name=="web")].image}')

if [[ -z "$PREVIOUS_IMAGE" ]]; then
    echo "ERROR: Cannot determine previous image."
    exit 1
fi

PREVIOUS_VERSION="${PREVIOUS_IMAGE##*:}"

echo "Deploying: $IMAGE"
echo "Previous:  $PREVIOUS_IMAGE"

check_health() {
    local expected="$1"
    local deadline=$((SECONDS + 30))
    local response

    while (( SECONDS < deadline )); do
        if response=$(curl -fsS --max-time 3 "$URL" 2>/dev/null); then
            if grep -Fq "Application Version: ${expected}" <<< "$response"; then
                return 0
            fi
        fi

        echo "Waiting for HTTP health check..."
        sleep 2
    done

    return 1
}

rollback() {
    echo
    echo "DEPLOYMENT FAILED: Restoring $PREVIOUS_IMAGE"

    "${KUBECTL[@]}" set image deployment/"$DEPLOYMENT" \
        "$CONTAINER=$PREVIOUS_IMAGE" -n "$NAMESPACE"

    "${KUBECTL[@]}" rollout status deployment/"$DEPLOYMENT" \
        -n "$NAMESPACE" --timeout=90s

    if check_health "$PREVIOUS_VERSION"; then
        echo "ROLLBACK SUCCESSFUL: $PREVIOUS_VERSION"
        exit 1
    fi

    echo "CRITICAL: Rollback HTTP verification failed."
    exit 1
}

echo
echo "[1/3] Updating Deployment..."

"${KUBECTL[@]}" set image deployment/"$DEPLOYMENT" \
    "$CONTAINER=$IMAGE" -n "$NAMESPACE"

echo
echo "[2/3] Waiting for rollout..."

if ! "${KUBECTL[@]}" rollout status deployment/"$DEPLOYMENT" \
    -n "$NAMESPACE" --timeout=90s; then
    rollback
fi

echo
echo "[3/3] Verifying HTTP health..."

if ! check_health "$VERSION"; then
    rollback
fi

echo
echo "======================================"
echo "DEPLOYMENT SUCCESSFUL"
echo "Version: $VERSION"
echo "Endpoint: $URL"
echo "======================================"

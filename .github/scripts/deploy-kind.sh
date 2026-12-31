#!/usr/bin/env bash
# Deploys the store into the kind cluster of the current job, for the end-to-end app flow's test
# gates while Torque is not connected (kind_deploy_script in end-to-end-app-flow.yaml).
#
# Same method as the upstream E2E Test workflow (.github/workflows/e2e-test.yml): the images are
# loaded into kind under the charts' default names and deployed with src/app/helmfile.yaml. The
# difference is where the images come from: the versions the flow picked, pulled from GHCR.
#
# Environment (set by the flow):
#   VARIANT           branch (this run's versions, from TAGS) or baseline (every component at :baseline)
#   IMAGE_REPOSITORY  ghcr.io/<owner>/<repo>
#   TAGS              JSON object, image -> tag, e.g. {"ui":"b42-1a2b3c4","cart":"baseline",...}
#   KIND_CLUSTER      kind cluster name (default kind)
#
# Logs go to stderr; the last line on stdout is the store's URL.

set -euo pipefail

: "${IMAGE_REPOSITORY:?}"
VARIANT="${VARIANT:-branch}"
[ -n "${TAGS:-}" ] || TAGS="{}"
cluster="${KIND_CLUSTER:-kind}"
root="$(cd "$(dirname "$0")/../.." && pwd)"
local_tag=flow
node_port=30000
helmfile_version=1.2.3

log() { echo "$@" >&2; }

# 1. The images: pull the flow's versions, rename them to what the charts expect, load into kind
while read -r name _paths image _input; do
  [[ -z "${name:-}" || "$name" == \#* ]] && continue
  if [ "$VARIANT" = baseline ]; then
    tag=baseline
  else
    tag=$(jq -r --arg i "$image" '.[$i] // "baseline"' <<< "$TAGS")
  fi
  src="$IMAGE_REPOSITORY/retail-store-sample-$image:$tag"
  dst="public.ecr.aws/aws-containers/retail-store-sample-$image:$local_tag"
  log "$name: $src"
  docker pull --quiet "$src" >&2
  docker tag "$src" "$dst"
  kind load docker-image "$dst" --name "$cluster" >&2
done < "$root/.github/scripts/components.txt"

# 2. helmfile (the upstream workflow gets it from mise; here only the binary is needed)
if ! command -v helmfile > /dev/null; then
  log "Installing helmfile $helmfile_version"
  curl -fsSL "https://github.com/helmfile/helmfile/releases/download/v${helmfile_version}/helmfile_${helmfile_version}_linux_amd64.tar.gz" \
    | sudo tar -xz -C /usr/local/bin helmfile
fi

# 3. Deploy every component; sync needs no helm-diff plugin. The helmfile templates read
#    IMAGE_REPOSITORY as an image override, so hide the flow's GHCR repository from them: the images
#    were loaded under the charts' default names above.
log "Deploying with src/app/helmfile.yaml"
env -u IMAGE_REPOSITORY IMAGE_TAG="$local_tag" NODE_PORT="$node_port" \
  helmfile sync -f "$root/src/app/helmfile.yaml" --wait >&2
kubectl wait --for=condition=Ready pod -l app.kubernetes.io/owner=retail-store-sample --timeout 300s >&2

# 4. The URL: the UI's NodePort on the control-plane container, reachable from the runner and from
#    containers on the kind network
ip=$(docker inspect -f '{{with index .NetworkSettings.Networks "kind"}}{{.IPAddress}}{{end}}' "${cluster}-control-plane")
url="http://$ip:$node_port"
for _ in $(seq 1 60); do
  curl -fsS -o /dev/null "$url/" && break
  sleep 5
done
curl -fsS -o /dev/null "$url/" || { log "The store does not answer at $url"; exit 1; }
log "Store is up at $url"
echo "$url"

#!/usr/bin/env bash
# Lists the image version of every component an environment deploys, as a markdown table.
#
# Usage: deploy-versions.sh <components-file> <variant>
#
# Environment:
#   MATRIX            JSON array of the components this run built (plan-builds.sh output), "[]" if none
#   VERSION           version tag this run gave its images (e.g. rc-b42-1a2b3c4 or v2026.12.26-42)
#   IMAGE_REPOSITORY  e.g. ghcr.io/owner/repo
#   GH_TOKEN, REPO    to read releases: a component that was not built deploys :baseline, whose
#                     version is the newest release that lists that component's image
#
# The "branch" variant deploys built components at VERSION and the rest at baseline; the
# "baseline" variant deploys every component at baseline.

set -euo pipefail

components_file="$1" variant="$2"
: "${MATRIX:=[]}" "${VERSION:=}" "${IMAGE_REPOSITORY:?}"

releases=$(gh release list --repo "$REPO" --limit 50 --json tagName --jq '.[].tagName' 2> /dev/null || true)
cache=$(mktemp -d)
trap 'rm -rf "$cache"' EXIT

released_version() {
  local image="$1" release found
  for release in $releases; do
    [ -f "$cache/$release" ] || gh release view "$release" --repo "$REPO" --json body --jq .body > "$cache/$release"
    found=$(grep -o "retail-store-sample-$image:[^\`]*" "$cache/$release" | head -1 || true)
    if [ -n "$found" ]; then
      echo "${found#*:} (release $release)"
      return
    fi
  done
  echo "baseline (no release lists it yet)"
}

echo "| Component | Version deployed | Source |"
echo "| --- | --- | --- |"
while read -r name _ image _; do
  [[ -z "${name:-}" || "$name" == \#* ]] && continue
  if [ "$variant" != "baseline" ] && jq -e --arg n "$name" 'any(.[]; .name == $n)' <<< "$MATRIX" > /dev/null; then
    echo "| $name | \`${VERSION:-unversioned}\` | built from this commit |"
  else
    echo "| $name | \`$(released_version "$image")\` | latest baseline |"
  fi
done < "$components_file"
echo ""
echo "Images: \`$IMAGE_REPOSITORY/retail-store-sample-<component>:<version>\`"

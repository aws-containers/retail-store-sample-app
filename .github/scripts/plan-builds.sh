#!/usr/bin/env bash
#
# Usage: plan-builds.sh <components-file>
#
# Decides which component images a CI run must build. A component is built
# when files under its paths (or under SHARED_PATHS) changed since BASE_REF,
# or when its baseline image does not exist yet. Every other component is
# deployed from its baseline image.
#
# Components file, one per line: <name> <path>[,<path>...] <image> <blueprint-input|->
#
# Environment:
#   BASE_REF          commit or ref to diff against; empty or unknown builds everything
#   BUILD_TAG         tag for images built by this run
#   IMAGE_TEMPLATE    image reference with {image} and {tag} placeholders
#   TAG_STYLE         "suffixed" (<tag>-<image>) or "plain" (<tag>)
#   SHARED_PATHS      space separated path prefixes that rebuild every component
#   SHARED_TAG_FROM   space separated components deployed through the shared image_tag input
#
# Writes to $GITHUB_OUTPUT:
#   matrix            JSON array of {name, image, ref, baseline_ref} to build
#   tags              JSON object mapping image -> full tag to deploy
#   component_inputs  comma separated <input>=<tag> pairs for the Torque blueprint
#   baseline_inputs   the same pairs with every component on its baseline image
#   changed           comma separated components whose sources changed, or "all"
#   shared_tag        BUILD_TAG when a SHARED_TAG_FROM component is built, else baseline

set -euo pipefail

components_file="$1"
: "${BUILD_TAG:?}" "${IMAGE_TEMPLATE:?}"
TAG_STYLE="${TAG_STYLE:-plain}"
BASELINE="baseline"

all=false
changed=""
if [ -n "${BASE_REF:-}" ] && git cat-file -e "${BASE_REF}^{commit}" 2>/dev/null; then
  changed=$(git diff --name-only "${BASE_REF}...HEAD")
else
  all=true
fi

matches() {
  local prefix file
  for prefix in "$@"; do
    while IFS= read -r file; do
      [[ -n "$file" && "$file" == "$prefix"* ]] && return 0
    done <<< "$changed"
  done
  return 1
}

full_tag() {
  if [ "$TAG_STYLE" = "suffixed" ]; then echo "$1-$2"; else echo "$1"; fi
}

image_ref() {
  local ref="${IMAGE_TEMPLATE//\{image\}/$1}"
  echo "${ref//\{tag\}/$2}"
}

shared_changed=false
if ! $all && [ -n "${SHARED_PATHS:-}" ]; then
  read -r -a shared_paths <<< "$SHARED_PATHS"
  matches "${shared_paths[@]}" && shared_changed=true
fi

matrix="[]"
tags="{}"
inputs=()
baseline_inputs=()
changed_components=()
shared_tag="$BASELINE"

while read -r name paths image input; do
  [[ -z "${name:-}" || "$name" == \#* ]] && continue

  baseline_ref=$(image_ref "$image" "$(full_tag "$BASELINE" "$image")")
  reason=""
  if $all; then
    reason="no base commit to compare with"
  elif $shared_changed; then
    reason="a shared file changed"
  else
    IFS=',' read -r -a component_paths <<< "$paths"
    if matches "${component_paths[@]}"; then
      reason="its source changed"
    elif ! docker buildx imagetools inspect "$baseline_ref" > /dev/null 2>&1; then
      reason="no baseline image yet"
    fi
  fi

  if [ -n "$reason" ]; then
    tag=$(full_tag "$BUILD_TAG" "$image")
    echo "build  $name: $reason"
    matrix=$(jq -c --arg n "$name" --arg i "$image" --arg r "$(image_ref "$image" "$tag")" --arg b "$baseline_ref" \
      '. + [{name: $n, image: $i, ref: $r, baseline_ref: $b}]' <<< "$matrix")
    [[ " ${SHARED_TAG_FROM:-} " == *" $name "* ]] && shared_tag="$BUILD_TAG"
    [ "$reason" = "its source changed" ] && changed_components+=("$name")
  else
    tag=$(full_tag "$BASELINE" "$image")
    echo "reuse  $name: $baseline_ref"
  fi

  tags=$(jq -c --arg i "$image" --arg t "$tag" '. + {($i): $t}' <<< "$tags")
  if [ "$input" != "-" ]; then
    inputs+=("${input}=${tag}")
    baseline_inputs+=("${input}=$(full_tag "$BASELINE" "$image")")
  fi
done < "$components_file"

{
  echo "matrix=$matrix"
  echo "tags=$tags"
  echo "component_inputs=$(IFS=','; echo "${inputs[*]:-}")"
  echo "baseline_inputs=$(IFS=','; echo "${baseline_inputs[*]:-}")"
  echo "shared_tag=$shared_tag"
  if $all || $shared_changed; then
    echo "changed=all"
  else
    echo "changed=$(IFS=','; echo "${changed_components[*]:-}")"
  fi
} >> "${GITHUB_OUTPUT:-/dev/stdout}"

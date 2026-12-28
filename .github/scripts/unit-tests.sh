#!/usr/bin/env bash
# Unit tests for one component, run by the end-to-end app flow before its image is built.
#   .github/scripts/unit-tests.sh <component>
# Exits non-zero when the tests fail, which stops the pipeline before anything is built.
# Writes one line for the run summary to $GITHUB_STEP_SUMMARY (when set).
set -euo pipefail
component="${1:?component}"
root="$(cd "$(dirname "$0")/../.." && pwd)"
summary() { echo "- \`$component\`: $1" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; echo "$component: $1"; }

case "$component" in
  ui|cart|orders)
    # the nx "test" target of the component: Java unit tests, integration tests excluded
    export JAVA_HOME="${JAVA_HOME_21_X64:-${JAVA_HOME:-}}"
    (cd "$root/src/$component" && ./mvnw -B -q test -DexcludedGroups=integration)
    summary "Java unit tests passed" ;;
  catalog|checkout)
    summary "no unit tests (the nx \"test\" target is empty; covered by test:integration)" ;;
  *)
    summary "no unit tests" ;;
esac

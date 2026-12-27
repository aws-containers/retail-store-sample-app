#!/usr/bin/env bash
# Decides whether an environment's test run passed the merge bar.
#
# Usage: pass-rate.sh <results.json> <min pass rate %> <variant> <app url> <gate.json out>
#
# Reads Playwright's JSON report and computes
#   pass rate = (passed + flaky) / (passed + failed + flaky) * 100
# Skipped tests do not count either way. A run with no executed tests scores 0.
# Writes the numbers to <gate.json out> (read by the ready-to-merge job), prints a
# markdown line, and exits 1 when the rate is below the minimum.

set -euo pipefail

results="$1" min="$2" variant="$3" url="$4" out="$5"

if [ -f "$results" ]; then
  stats=$(jq '.stats // {}' "$results")
else
  echo "::warning::No test results at $results; the suite did not run" >&2
  stats='{}'
fi

jq -n --argjson s "$stats" --arg min "$min" --arg variant "$variant" --arg url "$url" '
  ($s.expected // 0) as $passed | ($s.unexpected // 0) as $failed
  | ($s.flaky // 0) as $flaky | ($s.skipped // 0) as $skipped
  | ($passed + $failed + $flaky) as $ran
  | (if $ran > 0 then (($passed + $flaky) * 1000 / $ran | floor) / 10 else 0 end) as $rate
  | { variant: $variant, url: $url, passed: $passed, failed: $failed, flaky: $flaky,
      skipped: $skipped, ran: $ran, rate: $rate, min: ($min | tonumber),
      ok: ($ran > 0 and $rate >= ($min | tonumber)) }' > "$out"

jq -r '"**\(.variant)**: \(.rate)% passed (\(.passed + .flaky)/\(.ran), \(.failed) failed, \(.flaky) flaky, \(.skipped) skipped); merge bar \(.min)% → \(if .ok then "PASS" else "FAIL" end)"' "$out"

jq -e '.ok' "$out" > /dev/null

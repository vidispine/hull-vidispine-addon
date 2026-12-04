#!/usr/bin/env bash
# Render a Gauge test case with plain `helm template`, the same way step_impl/tools.py does,
# without Gauge. Usage (from anywhere in the repo):
#   bash .claude/skills/test/render.sh <case> [suite,suite...] [values-file] [out-dir]
# e.g. bash .claude/skills/test/render.sh job pod      -> objects as job.spec sees them
# <case> is a folder in files/test/HULL/sources/cases (lowercase kind). "basic" is always added
# as the last suite, like in tools.py. Suites get <OBJECT_TYPE> -> <case>; suites and
# hull-vidispine-addon.yaml get helm.sh/hook -> safe, as tools.py copyfile() does.
# The chart is staged in a new temporary directory, never in <out-dir>, which only gets rendered.yaml.
set -euo pipefail

CASE="${1:?usage: render.sh <case> [suites] [values-file] [out-dir]}"
SUITES="${2:-}"
VALUES="${3:-values.hull.yaml}"
REPO="$(git rev-parse --show-toplevel)"
ADDON="$REPO/hull-vidispine-addon"
TEST="$ADDON/files/test/HULL"
WORK="$(mktemp -d)"
OUT="${4:-$WORK}"
CHART="$WORK/hull-test"
# Without <out-dir> the staged chart stays next to rendered.yaml for inspection.
[ "$OUT" = "$WORK" ] || trap 'rm -rf "$WORK"' EXIT

mkdir -p "$OUT"
cp -r "$TEST/sources/charts/hull-test" "$WORK/"
cp -r "$TEST/sources/cases/$CASE/." "$CHART/"
mkdir -p "$CHART/charts/hull-vidispine-addon"
cp -r "$ADDON/Chart.yaml" "$ADDON/values.yaml" "$ADDON/templates" "$CHART/charts/hull-vidispine-addon/"
sed 's#helm.sh/hook#safe#g' "$ADDON/hull-vidispine-addon.yaml" > "$CHART/hull-vidispine-addon.yaml"

args=(-f "$CHART/hull-vidispine-addon.yaml")
IFS=',' read -r -a list <<< "${SUITES:+$SUITES,}basic"
for s in "${list[@]}"; do
  sed -e "s/<OBJECT_TYPE>/$CASE/g" -e 's#helm.sh/hook#safe#g' \
    "$TEST/sources/cases/$s/$s.values.hull.yaml" > "$CHART/$s.values.hull.yaml"
  args+=(-f "$CHART/$s.values.hull.yaml")
done
args+=(-f "$CHART/$VALUES")

helm template "$CHART" --name-template release-name "${args[@]}" > "$OUT/rendered.yaml"
echo "Rendered to $OUT/rendered.yaml:" >&2
grep '^kind:' "$OUT/rendered.yaml" | sort | uniq -c >&2

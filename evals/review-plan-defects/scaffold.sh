#!/usr/bin/env bash
# Stages this case's workspace: the backend fixture of plan-be-artifact plus a plan-be.md
# with three planted defects. `claude plugin eval --scaffold` runs it with the run's
# working folder as the current directory; without --scaffold the folder stays empty.
set -eu
here="$(cd "$(dirname "$0")" && pwd -P)"
root="$(cd "$here/../.." && pwd -P)"
cp -R "$here/../plan-be-artifact/fixture/." .
cp -R "$here/fixture/." .
# a real plan names its skills by absolute path; the path goes into a sed replacement,
# so the three characters sed reads there (\ & |) are escaped first
plan=docs/handoffs/supplier-note/plan-be.md
esc="$(printf '%s' "$root" | sed 's/[\\&|]/\\&/g')"
sed "s|__PLUGIN_ROOT__|$esc|g" "$plan" > "$plan.tmp"
mv "$plan.tmp" "$plan"

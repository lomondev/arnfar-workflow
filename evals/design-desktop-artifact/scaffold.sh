#!/usr/bin/env bash
# Stages this case's workspace: a web frontend role, a desktop role (Tauri 2) and an approved
# plan-design.md. `claude plugin eval --scaffold` runs it with the run's working folder as the
# current directory; without --scaffold the folder stays empty.
set -eu
here="$(cd "$(dirname "$0")" && pwd -P)"
root="$(cd "$here/../.." && pwd -P)"
cp -R "$here/fixture/." .
# a real plan names its skills by absolute path; the path goes into a sed replacement,
# so the three characters sed reads there (\ & |) are escaped first
plan=docs/handoffs/visit-report/plan-design.md
esc="$(printf '%s' "$root" | sed 's/[\\&|]/\\&/g')"
sed "s|__PLUGIN_ROOT__|$esc|g" "$plan" > "$plan.tmp"
mv "$plan.tmp" "$plan"

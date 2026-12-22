#!/usr/bin/env bash
# Stages this case's workspace. `claude plugin eval --scaffold` runs it with the run's
# working folder as the current directory; without --scaffold the folder stays empty.
set -eu
here="$(cd "$(dirname "$0")" && pwd -P)"
cp -R "$here/fixture/." .

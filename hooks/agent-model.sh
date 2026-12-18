#!/usr/bin/env bash
# Runs agent-model.mjs on node or bun, whichever the machine has. With neither, the
# launch goes on unchanged (exit 0, no output): the model rule is then only the skill's.
here="$(cd "${0%/*}" && pwd -P)"
if command -v node >/dev/null 2>&1; then exec node "$here/agent-model.mjs" "$@"
elif command -v bun >/dev/null 2>&1; then exec bun "$here/agent-model.mjs" "$@"
fi
exit 0

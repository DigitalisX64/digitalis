#!/usr/bin/env bash
# Lint documentation in the digitalis repository.
#
#   ./lint.sh          check all Markdown files
#   ./lint.sh --fix    auto-fix safe formatting issues where supported
set -uo pipefail
cd "$(dirname "$0")"

if command -v markdownlint-cli2 >/dev/null 2>&1; then
  LINTER=(markdownlint-cli2)
elif command -v npx >/dev/null 2>&1; then
  LINTER=(npx --yes markdownlint-cli2)
else
  echo "markdownlint-cli2 not found (install with: npm install -g markdownlint-cli2)" >&2
  exit 1
fi

"${LINTER[@]}" "$@"

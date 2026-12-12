#!/usr/bin/env bash
# Lint documentation in the digitalis repository.
#
#   ./lint.sh          check all Markdown files
#   ./lint.sh --fix    auto-fix safe formatting issues where supported
set -uo pipefail
cd "$(dirname "$0")"

CI_VERSION="0.24.2"

if [ "${LINT_USE_NPX:-0}" != "1" ] && command -v markdownlint-cli2 >/dev/null 2>&1; then
  help_out="$(markdownlint-cli2 --help 2>&1 || true)"
  first_line="${help_out%%$'\n'*}"
  if ! printf '%s\n' "$first_line" | grep -q "v${CI_VERSION}"; then
    echo "note: local '${first_line}' differs from CI v${CI_VERSION}; run 'LINT_USE_NPX=1 ./lint.sh' to match CI" >&2
  fi
  LINTER=(markdownlint-cli2)
elif command -v npx >/dev/null 2>&1; then
  LINTER=(npx --yes "markdownlint-cli2@${CI_VERSION}")
else
  echo "markdownlint-cli2 not found (install with: npm install -g markdownlint-cli2@${CI_VERSION})" >&2
  exit 1
fi

"${LINTER[@]}" "$@"

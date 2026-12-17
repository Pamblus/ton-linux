#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
acton=${ACTON:-acton}
version=$("$acton" --version)
case "$version" in
  'acton 1.2.1'|'acton 1.2.1 '*) ;;
  *) printf 'Expected Acton 1.2.1, got %s\n' "$version" >&2; exit 2 ;;
esac
"$acton" test

#!/usr/bin/env bash
set -euo pipefail
unset PYTHONOPTIMIZE
cd "$(dirname "${BASH_SOURCE[0]}")/.."
sha256sum --strict -c SHA256SUMS
python3 - <<'PY'
import ast
from pathlib import Path
assert Path("evidence/cold-uart.bin").stat().st_size == 3396
assert Path("evidence/cold-uart.bin").read_bytes().endswith(b"~ # ")
assert Path("evidence/warm16-uart.bin").read_bytes() == b"echo READY\r\nREADY\r\n~ # "
for path in Path("guest/patches").glob("*.py"):
    ast.parse(path.read_bytes(), filename=str(path))
print("UART transcripts and guest patch syntax: OK")
PY
for path in tools/*.sh guest/patches/*.sh; do bash -n "$path"; done
python3 tools/transcript.py
python3 benchmarks/verify.py
for path in replay/*.sh; do bash -n "$path"; done

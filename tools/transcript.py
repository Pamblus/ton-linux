"""Render the recorded serial stream without emitting terminal control codes."""
import re
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[1] / "evidence"
raw = (root / "cold-uart.bin").read_bytes()
clean = re.sub(rb"\x1b\[[0-9;]*m", b"", raw)
clean = re.sub(rb"\r+\n", b"\n", clean)
clean = bytes(b for b in clean if b == 10 or 32 <= b < 127)
text = b"\n".join(line.rstrip() for line in clean.splitlines()) + b"\n"
cursor = 0
for token in (b"Linux version 6.1.14", b"Run /init as init process",
              b"Welcome to Buildroot", b"buildroot login: root", b"~ #"):
    cursor = text.index(token, cursor) + len(token)
target = root / "cold-uart.txt"
if sys.argv[1:] == ["--write"]:
    target.write_bytes(text)
elif target.read_bytes() != text:
    raise SystemExit("Serial preview differs from the capture")
else:
    print("Serial milestones and readable transcript: OK")

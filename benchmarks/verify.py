"""Cross-check exported local TVM measurements without a guest image."""
import csv
from pathlib import Path

base = Path(__file__).parent


def read(name):
    with (base / (name + ".csv")).open() as stream:
        return [{k: int(v) for k, v in row.items()} for row in csv.DictReader(stream)]


def check(rows, count, end, gas, uart):
    assert len(rows) == count
    assert rows[-1]["uart_bytes"] == uart
    assert sum(r["gas"] for r in rows) == gas
    step = 0
    digest = rows[0]["input_hash"]
    for i, row in enumerate(rows, 1):
        assert row["segment"] == i and row["start"] == step < row["end"]
        assert row["input_hash"] == digest
        step, digest = row["end"], row["output_hash"]
    assert step == end
    print(f"{count} segments, {step:,} instructions, {gas:,} gas")


if not __debug__:
    raise SystemExit("Run Python without -O")
direct, capped, messages = map(read, ("continuous", "capped", "messages"))
check(direct, 134, 39575113, 146070822008, 3396)
check(capped, 16, 348237, 839834481, 207)
assert len(messages) == 961 and max(m["gas"] for m in messages) == 935120
cursor = 0
for row in capped:
    step, gas = row["start"], 0
    while cursor < len(messages) and messages[cursor]["segment"] == row["segment"]:
        m = messages[cursor]
        assert m["start"] == step < m["end"]
        assert 0 < m["gas"] <= m["limit"] == 1000000
        gas += m["gas"]
        step = m["end"]
        cursor += 1
    assert step == row["end"] and gas == row["gas"]
assert cursor == len(messages)
print("961 capped messages reconciled")

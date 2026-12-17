# How to audit the results

[Technical index](SPEC.md) · [Measurement tables](../benchmarks/README.md)

1. **Artifact integrity.** Run `bash tools/check.sh` to check the pinned files, transcript and ledgers. A matching digest does not establish how the original bytes were produced.
2. **Ledger consistency.** The [verifier](../benchmarks/verify.py) checks adjacent steps and storage hashes and reconciles every capped message with its batch. Treat decimal hashes as integers or strings.
3. **Execution.** With the exact [inputs](REPRODUCE.md), the [harness](../replay/run.sh) compiles the reference CPU and generates local Acton tests. The C model supplies expected state. TVM continues from its own preceding result.
4. **Network history.** Inspect the [Testnet boundaries](../evidence/README.md). Historical net spend uses balance accounting. Transaction gas alone cannot reconstruct it.

## Recalculate the per-message distribution

Run from the repository root with Python 3.

```python
import csv
from statistics import median

with open("benchmarks/messages.csv") as f:
    rows = list(csv.DictReader(f))
gas = [int(r["gas"]) for r in rows]
print(len(gas), min(gas), median(gas), max(gas), sum(gas))
```

Expected output is `961 34051 892002 935120 839834481`. This is a distribution over messages in one run. The largest message covers steps 167,933–168,137 in batch 5. The remaining 64,880 gas at that peak is specific to the recorded one-million limit.

For the direct run divide 146,070,822,008 by 39,575,113 for the workload average. This ratio cannot predict the cost of a particular instruction.

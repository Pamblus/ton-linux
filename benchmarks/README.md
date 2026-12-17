# Local TVM measurements

Run `python3 benchmarks/verify.py`. The tables come from successful Acton REPLAY_EXEC, REPLAY_IN, REPLAY_OUT, REPLAY_RESET and CAPPED_MSG records. Failed pilots are excluded.

| Data | Interval | Interpretation |
|---|---|---|
| [continuous.csv](continuous.csv) | Reset to root prompt | 134 direct calls, 146,070,822,008 compute gas |
| [capped.csv](capped.csv) | Reset to first serial line | 16 batches, 839,834,481 compute gas |
| [messages.csv](messages.csv) | Same capped run | 961 individual Run messages, peak 935,120 |

Start and end are cumulative instruction counters. Gas is per row. UART bytes are cumulative. Hashes are decimal TVM storage hashes. Blocks counts serialized RAM shards. Parse the hashes as integers or strings to avoid spreadsheet rounding.

The verifier checks arithmetic and continuity within each run. It cannot recompute storage hashes without executing the [replay](../replay/README.md). Local transaction overhead changes the cost of the same interval. Through step 348,237 direct execution used 760,528,049 gas, so capped execution used about 10.43% more. Do not extrapolate this factor to the shell.

## Earlier optimization experiments

These are historical windows from separate builds. They are not additive savings on the current boot.

| Workload | Before | After | Change |
|---|---:|---:|---|
| Initial 100,000 instructions | 383,166,992 | 3,079,398 | Baseline → V3 |
| echo TON | 699,708,811 | 686,257,181 | Baseline → V3 |
| First 984,917 instructions | 2,958,790,801 | 2,953,286,607 | V4 → V5 |
| Zero fill, 26.7M–26.8M, direct | 447,402,676 | 21,584,003 | V4 → V5 |
| Same zero fill, transactions | 483,649,198 | 60,690,300 | V4 → V5 |
| Copy window, cold3 | 175,471,491 | 176,005,714 | V4 → V5 regression |

V5 recognized a repeated store sequence and translated the loop ahead of time. Its biggest savings were specific to zero filling. The copy window got slightly more expensive. These figures do not characterize a full V5 run to login.

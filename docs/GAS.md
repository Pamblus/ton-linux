# Gas accounting

[Measurements](EXPERIMENTS.md) · [Execution loop](../contracts/RvCore.tolk)

The direct boot consumed 146,070,822,008 compute gas for 39,575,113 instructions, approximately 3,691 gas per instruction averaged over that workload. A direct segment can exceed a normal message budget. Dividing this total by the message limit cannot predict the number of transactions.

| Local phase | Calls | Total compute gas | Peak per call |
|---|---:|---:|---:|
| Reset to first serial output | 961 Run | 839,834,481 | 935,120 |
| Restore 16 MiB fragments | 197 Load16 | 131,757,452 | 762,331 |
| Seal restored RAM | 1 | 4,755 | 4,755 |
| Execute echo READY | 899 Run | 803,497,182 | 956,483 |

The command row excludes Keys. The core checks gasNow() < 865000 before a limited loop iteration. The last iteration and state persistence still cost gas, so the guard is not a peak guarantee.

For comparisons record guest hashes, initial steps, terminal condition, execution mode, per-call compute gas, failed calls, final RAM hash and UART bytes. Keep storage, forwarding and action fees separate. No live network price is inferred here.

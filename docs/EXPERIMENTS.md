# Experiment log

| Experiment | Result | Scope |
| --- | --- | --- |
| Guest startup cleanup | 45.67M → 39.58M RISC-V instructions to root shell | C reference; combined DTB/init/devlinks changes |
| Dirty-page cache | −3.27% to first UART; −2.67% through 984,917 instructions | Direct local TVM; full state and output matched |
| Empty init-script scan | −58.75% compute gas | Measured only from hostname to getty; not full boot |
| 12 MiB full cold boot | 39,575,113 instructions; 146,070,822,008 direct compute gas; 3,396 UART bytes; 134 checkpoints | Local TVM; full RAM matched |
| Cold reset to first UART | 961 Run messages; 839,834,481 compute gas; peak 935,120 | Ordinary local capped transactions, not full boot |
| 16 MiB warm load | 197 Load16 messages + Seal; 131,757,452 + 4,755 compute gas; peak Load16 762,331 | Ordinary local capped transactions |
| 16 MiB warm command | 1 Keys + 899 Run; 142,139 guest instructions; 803,497,182 Run gas; peak 956,483 | Exact output: `echo READY\r\nREADY\r\n~ # `; new UART bytes only |

The warm and cold experiments use different initial states and harnesses. These numbers do not estimate a current GRAM price. The 16 MiB Run result is local; the historical Testnet transaction used a different, earlier warm setup.

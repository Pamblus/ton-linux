# From reset to a root shell

[Technical index](SPEC.md) · [Serial capture](../evidence/cold-uart.txt) · [Checkpoint ledger](../benchmarks/continuous.csv)

| Direct TVM segment | End step | UART bytes | Milestone |
|---:|---:|---:|---|
| 1 | 348,237 | 207 | First kernel line |
| 2 | 600,000 | 392 | Early boot continues from stored state |
| 125 | 36,886,947 | 3,333 | Buildroot login prompt |
| 134 | 39,575,113 | 3,396 | BusyBox root prompt, 181 serialized RAM blocks |

1. The harness prepares the 12 MiB image and device tree. Reset starts at 0x80000000.
2. The kernel selects early serial output, initializes memory and switches to ttyS0. Repeated console lines are present in the capture.
3. Linux frees init memory and invokes /init. Buildroot requests a login.
4. The [test generator](../replay/gen_replay.py) supplies the five bytes 72 6f 6f 74 0a in hexadecimal after the login prompt. The guest then reaches the shell. No post-login command is included in these 134 segments.

The [capped run](../benchmarks/capped.csv) ends at the first row's instruction count after 16 batches. The earlier Testnet account began with a different, already booted state.

With [pinned guest inputs](REPRODUCE.md), run `bash replay/run.sh direct ./guest-build 2`. Inspect REPLAY_OUT from segment 1 and REPLAY_IN from segment 2. At the handoff the step, storage hash and RAM block count must agree.

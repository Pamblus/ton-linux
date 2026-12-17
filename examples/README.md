# Guest experiments

These sources target 32-bit RISC-V Linux inside the emulator. They are separate from the contract smoke tests. The C programs use guest system calls and need a compatible NOMMU executable build. This directory does not include a packaged root filesystem or prebuilt programs.

| Example | Scope |
|---|---|
| [BusyBox commands](busybox/commands.json) · [console](busybox/console.txt) | C reference guest only. Shell pipes, files, process exit status and same-boot state. Run inside a fresh guest only. |
| [GCD](guest-proof-workloads/native-gcd.c) | Two decimal inputs, result returned via the process exit code. The stage log covers the broader workload suite. |
| [File counter](file-counter/count.c) | Guest file I/O across invocations |
| [FSK decoder](radio-fsk/decode.c) | Synthetic two-frequency samples with known timing, four samples per bit. No antenna or receiver involved. |
| [Fixed Huffman](gzip-fixed/gunzip-fixed.c) | Restricted gzip decoder |
| [Dynamic Huffman](gzip-dynamic/gunzip.c) | Single member, no optional flags, up to 255 input and 512 output bytes |
| [Tiny BASIC](tiny-basic/tiny.c) | Interpreter source and two sample programs. The archived supervisor record was incomplete. |

Where present, stages.txt contains only completed historical stage records. These can include setup and data transfer. The gas figures are not isolated program costs. The commands and programs are not independently replayed by the boot harness.

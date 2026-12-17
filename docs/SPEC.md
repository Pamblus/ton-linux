# Machine specification

[Русский](SPEC.ru.md) · [Project overview](../README.md)

This specification covers the 12 MiB Tolk core used for the measured Linux 6.1.14 NOMMU boot. The separate 16 MiB loader and the historical Testnet snapshot have different starting states.

| Parameter | 12 MiB contract |
|---|---|
| Registers | 32 × 32 bits, x0 fixed at zero |
| Instruction / step counter | 32 / 64 bits |
| RAM addresses | `0x80000000`–`0x80BFFFFF` |
| Storage layout | 120 bytes per page, 425 pages per block |
| RAM blocks at the shell | 181 / 247 |
| Timer sampling | Every 1,024 guest instructions, phase adjusted |
| Output limit | 4 096 bytes per input buffer |

## Execution profile

Direct TVM reached the shell in 39,575,113 instructions. Average compute gas per instruction was 3,690.98 across this boot. The last checkpoint stored 181 RAM blocks. This count cannot be used as a physical memory or TVM cell count.

The separate capped run reached the first line in 961 messages. Minimum, median and maximum compute gas were 34,051, 892,002 and 935,120. Even though the loop checks gas before starting another iteration at 865,000, it still has to complete that iteration and save state.

## Client checklist

Use progress() for committed steps and waiting() for input readiness. Decode output() as Devices. Read bytes in index order before Keys resets the buffer. A matching shell prompt can stop execution early. Compare snapshot() hashes for whole-machine continuity. memoryHash() covers only RAM.

## Technical references

- [CPU, registers and getters](CPU.md) · [Instruction matrix](ISA.md)
- [Sparse memory](MEMORY.md) · [Serial console and timer](DEVICES.md)
- [Boot sequence](BOOT.md) · [Messages](PROTOCOL.md)
- [Optimizations](OPTIMIZATIONS.md) · [Measurement method](RESEARCH.md)
- [FAQ and exit codes](LIMITATIONS.md) · [Source code](../contracts/RvCore.tolk)

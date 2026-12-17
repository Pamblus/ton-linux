# Storage and sparse RAM

[Source and serializers](../contracts/types.tolk) · [Execution loop](../contracts/RvCore.tolk)

Storage contains the owner address, sealed and waiting flags, a register cell, 32-bit csr, RAM dictionary, 32-bit pc, 64-bit steps, a Devices reference and Clock. packRegs puts x0–x15 in the first cell and x16–x31 in a reference, 32 bits per register. Devices keeps serial input, cursor, output dictionary and timing state. Clock records the compare value, trap state and interrupt counters.

## Translate an address

For the 12 MiB core use guest addresses in [0x80000000, 0x80c00000). The upper endpoint is excluded. Page here means a storage unit in TVM.

```python
offset = address - 0x80000000
assert 0 <= offset < 12 * 1024**2
tag, byte = divmod(offset, 120)
block, group = tag // 425, (tag // 17) % 25
slot = tag % 17
```

| Offset in bytes | Block | Group | Slot | Byte |
|---:|---:|---:|---:|---:|
| 119 | 0 | 0 | 0 | 119 |
| 120 | 0 | 0 | 1 | 0 |
| 2,040 | 0 | 1 | 0 | 0 |
| 51,000 | 1 | 0 | 0 | 0 |

A block covers 25 × 17 × 120 = 51,000 bytes. The last of 247 possible blocks is partial. An absent block or group reads as zero.

```mermaid
flowchart TD
    R[RAM dictionary · uint24] --> B[Block]
    B --> G[Group dictionary · uint8]
    G --> P[Slot 0 · 960 bits]
    P --> A[Slots 1–4]
    P --> C[Slots 5–8]
    P --> D[Slots 9–12]
    P --> E[Slots 13–16]
```

For slot j > 0, select reference floor((j−1)/4) and follow (j−1) mod 4 first references. flushPage rebuilds the affected path. The synthetic instruction test stores numeric 32-bit words. Copying an arbitrary byte stream into a cell without checking word order can change the instruction fetched.

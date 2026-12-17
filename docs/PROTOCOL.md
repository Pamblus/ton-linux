# Internal messages · 12 MiB core

[Handler](../contracts/RvCore.tolk) · [Wire types](../contracts/types.tolk) · [Storage](MEMORY.md)

The first 32 bits select the operation. Integers below are unsigned, ^Cell denotes a reference. An empty body returns immediately. The owner can send all six operations. The only other accepted sender is the contract itself for Continue (exit 110).

| Message | Tag | Fields in order | Preconditions and effects |
|---|---|---|---|
| Load | 0x4c4f4144 | key:uint24 block:^Cell | Unsealed, key < 247. Replaces that RAM block (141). |
| Seal | 0x5345414c | expected:uint256 | Unsealed. Hash of serialized RAM dictionary must match (142). Sets sealed and waiting. |
| Keys | 0x4b455953 | bytes:^Cell | Sealed and waiting. Replaces consumed input and clears output. Follow with Run. |
| Run | 0x72697363 | budget:uint32 | Sealed and runnable, positive budget (143, 164). Read steps to learn actual progress. |
| Start | 0x47535441 | expected:uint64 limit:uint8 bytes:^Cell | Like Keys, also checks steps and begins a chain. |
| Continue | 0x474e5854 | expected:uint64 limit:uint8 | Sealed, runnable and steps equal expected (156). |

Input must be nonempty, byte aligned and reference-free (152). The previous input must have been consumed (151). Calling Keys while running fails with 154. Save the previous output before replacing it.

## Chained execution

Start and Continue require limit 1–160 and at least 70,000,000 nanotons of incoming value (157). Each requests up to 10,000 instructions. When still runnable, with limit > 1 and at least 145,000,000 incoming nanotons, the contract sends itself Continue with the new steps and limit minus one. Otherwise the refund branch starts at 80,000,000. These are implementation thresholds, not fee quotes.

The expected counter protects against stale continuations. It does not authenticate a snapshot. Seal compares a hash supplied by the owner. Clients must verify the intended guest independently. The [16 MiB loader](../experiments/warm16/) uses different source.

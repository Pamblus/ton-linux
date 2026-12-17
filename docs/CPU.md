# Processor and execution model

[Technical index](SPEC.md) · [Decoder](../contracts/RvCore.tolk) · [State types](../contracts/types.tolk)

The measured guest uses a single 32-bit RISC-V execution context. The CPU fetches a 32-bit word at the current PC. Sequential execution advances four bytes. A branch, jump or trap can override the next address. The core checks four-byte alignment before committing it (exit 116).

| State | Representation | When it changes |
|---|---|---|
| x0–x31 | 32 unsigned words in two cells | Writeback masks to 32 bits and skips x0 |
| pc | uint32 | Next instruction address |
| steps | uint64 | Actual guest instructions consumed |
| csr | uint32 | Machine status bits, trap entry and return |
| Clock | Compare, trap registers, counters and timestamps | Timer, ECALL, CSR operations and MRET |
| Devices | Privilege mode, reservation, timer phase, serial state | MMIO, traps and atomic operations |

## Following a Run

1. The handler checks sender, state and a positive instruction budget. See [message tags](PROTOCOL.md).
2. The loop computes the guest tick from the target step and remaining budget. Fetch can read a dirty cached page before it has been committed.
3. The decoder dispatches by opcode. [Instruction coverage](ISA.md) describes the implemented paths.
4. A limited loop checks gas before starting another iteration. A shell prompt can also stop execution.
5. The core flushes both dirty data pages, saves the devices and clock, advances steps by budget minus unused instructions and packs the registers.

For a concrete example the [smoke test](../tests/emulator-smoke.test.tolk) starts at 0x80000000. Two ADDI instructions produce x5 = 42 and x6 = 45. The final PC is 0x80000008 and steps is 2. This test invokes execute directly, so it does not exercise sender checks or fees.

## Read-only methods

| Getter | Result |
|---|---|
| progress() | Committed guest instruction count |
| waiting() | Input-wait flag, including the state immediately after Seal |
| output() | Devices cell. Decode its output dictionary using bytesWritten |
| snapshot() | Complete serialized contract storage |
| memoryHash() | Hash of the serialized RAM dictionary only |
| loaded() | Before Seal, bit k indicates loaded block k. After Seal returns −1 |

A RAM hash cannot replace a storage hash in a checkpoint comparison. Two PCs can refer to the same unchanged RAM. The [replay](../replay/README.md) checks serialized storage across calls.

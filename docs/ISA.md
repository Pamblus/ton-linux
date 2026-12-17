# Instruction coverage

[Technical index](SPEC.md) · [Tolk implementation](../contracts/RvCore.tolk) · [C reference](../replay/reference/mini-rv32ima.h)

RV32IMA describes the target of the measured Linux build. The table maps decoder paths by inspection. There is no published RISC-V compliance suite result for this core.

| Family | Decoder paths | Boundaries |
|---|---|---|
| Integer | ADD, SUB, shifts, signed and unsigned comparisons, XOR, OR, AND and immediate forms | 32-bit writeback. Shift counts use five low bits |
| Upper immediates | LUI, AUIPC | AUIPC uses the current PC |
| Control flow | JAL, JALR, BEQ, BNE, BLT, BGE, BLTU, BGEU | Next PC must be four-byte aligned |
| Memory | LB, LBU, LH, LHU, LW, SB, SH, SW | Alignment and width checks. RAM and MMIO use distinct paths |
| M | MUL, MULH, MULHSU, MULHU, DIV, DIVU, REM, REMU | Zero divisor returns all ones for division and the dividend for remainder |
| A | LR.W, SC.W, AMOADD, AMOSWAP, AMOXOR, AMOOR, AMOAND, AMOMIN/MAX and unsigned variants | Word operations. Reservation uses a stored address. SC returns 0 on success and 1 on failure |
| System | ECALL, WFI, MRET, selected CSR read/write, set and clear operations | Guest-specific privilege and timer model |
| Ordering | Opcode 0x0f | Accepted without register writeback. No multicore ordering model |

## Machine registers

The persistent paths cover mstatus (0x300), mie (0x304), mtvec (0x305), mscratch (0x340), mepc (0x341), mcause (0x342) and mtval (0x343). Identification reads and selected PMP and mip accesses have restricted handling. Other unsupported CSR operations can exit with 117.

The decoder fetches fixed 32-bit instructions. Do not assume compressed instructions, hardware floating point, a virtual-memory MMU or general peripheral compatibility. For a new binary check the target ISA, ABI and Linux executable format separately. See [guest examples](../examples/README.md).

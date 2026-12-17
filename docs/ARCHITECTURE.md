# Architecture

The contract emulates a 32-bit RISC-V guest (RV32IMA) with a serial console and timer. Registers, PC, control state, guest RAM and devices live in contract state. RAM is represented sparsely in TVM cells; 12 or 16 MiB is the addressable guest memory range, not a reservation of that much physical RAM on chain.

The host packages initial guest RAM into fragments. The warm experiment loads the fragments into empty RAM with already captured CPU and device state, then seals the image. A Keys message provides serial input; Run advances the guest in bounded steps. Verified local runs resumed from the previous transaction's actual account state.

The 12 MiB cold experiment is different: it starts at reset. Each direct-TVM segment continues from the preceding real result; an independent C emulator supplies comparison state, never continuation state. A separate gas-capped test started from reset and reached the first UART output only.

## Following a guest instruction

1. [onInternalMessage](../contracts/RvCore.tolk) decodes the operation and checks the sender and state. [Protocol](PROTOCOL.md) lists the exact tags.
2. execute restores register words and device state. The 12 MiB memory window starts at 0x80000000. A normal sequential instruction advances pc by four. A branch or trap changes that path.
3. Reads consult the current page state before the backing [RAM dictionary](MEMORY.md). The core includes specialized paths for selected sequences. A successful Linux boot does not establish full ISA conformance.
4. A limited call may stop before spending its entire instruction budget. The next invocation must use the committed counter and storage. See [gas accounting](GAS.md).

## Guest devices

| Address | Behavior in this core |
|---|---|
| 0x10000000 | Serial receive and transmit byte |
| 0x10000005 | UART status, 97 with pending input and 96 otherwise |
| 0x11004000 / 0x11004004 | Timer compare halves |
| 0x1100bff8 / 0x1100bffc | Timer counter halves |

The output dictionary is bounded at 4,096 bytes (exit 153). A new Keys message resets output, so a client should archive it before the next command.

## From reset to a shell

The guest kernel is Linux 6.1.14 NOMMU. The [capture](../evidence/cold-uart.txt) shows the serial console, /init, Buildroot login and the root prompt. Login input belongs to the test harness. The separate warm command starts after login. Its output cannot be appended to the cold log as a single run.
